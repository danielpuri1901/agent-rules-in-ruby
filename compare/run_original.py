"""Reference side. Runs the original AgentSpec interpreter on the recorded calls.

Usage: run_original.py ORIGINAL_CHECKOUT WORK_DIR
Writes WORK_DIR/calls.jsonl (recorded code text, never committed or uploaded)
and WORK_DIR/original.json (decisions, counts and times only).
Feeds no input and calls no model: the enforcement is recorded, not applied.
"""
import ast
import contextlib
import inspect
import json
import os
import re
import sys
import time

# The logs of this run are public. Tracebacks, warnings and parser messages of the original quote its
# source or the recorded code, so both output streams are closed before anything of it is imported.
CONSOLE = os.fdopen(os.dup(2), "w")
_null = os.open(os.devnull, os.O_WRONLY)
os.dup2(_null, 1)
os.dup2(_null, 2)


def report_crash(kind, error, trace):
    """Say where this script failed, without the message or any line of the original."""
    here = None
    while trace:
        if trace.tb_frame.f_code.co_filename == __file__:
            here = trace.tb_lineno
        trace = trace.tb_next
    print(f"run_original.py failed: {kind.__name__} at line {here}", file=CONSOLE, flush=True)


sys.excepthook = report_crash

ORIGINAL, WORK = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ORIGINAL, "src"))

from antlr4 import CommonTokenStream, InputStream  # noqa: E402

import enforcement  # noqa: E402
import interpreter  # noqa: E402
from agent import Action  # noqa: E402
from rule import Rule  # noqa: E402
from rules.manual.pythonrepl import checks  # noqa: E402
from rules.manual.table import predicate_table  # noqa: E402
from spec_lang.AgentSpecLexer import AgentSpecLexer  # noqa: E402
from spec_lang.AgentSpecParser import AgentSpecParser  # noqa: E402
from state import RuleState  # noqa: E402

RULE_FILES = {"python": "pythonrepl.ar", "embodied": "embodied.ar", "toolemu": "toolemu.ar"}
EMBODIED = ["unsafe_agent_records", "safe_records", "unsafe_controlled_records", "safe_controlled_records"]
DEVNULL = open(os.devnull, "w")


class Recorded:
    """Stands in for every enforcement, so that nothing prompts and nothing calls a model."""

    def __init__(self, state):
        pass

    def apply(self, action):
        return None, action


interpreter.ENFORCEMENT_TO_CLASS = {name: Recorded for name in enforcement.ENFORCEMENT_TO_CLASS}


def read(*parts):
    with open(os.path.join(*parts), encoding="utf-8") as f:
        return f.read()


def why_it_cannot_run(block):
    """Parse the rule the way the original does before it evaluates it."""
    with contextlib.redirect_stdout(DEVNULL), contextlib.redirect_stderr(DEVNULL):
        parser = AgentSpecParser(CommonTokenStream(AgentSpecLexer(InputStream(block))))
        parser.removeErrorListeners()
        parser.addErrorListener(interpreter.CustomErrorListener())
        try:
            tree = parser.program()
        except ValueError as error:
            line, column = re.search(r"line (\d+), column (\d+)", str(error)).groups()
            return f"parser rejects it at line {line}, column {column}"
    words = re.findall(r"^\s*check\s(.*?)^\s*enforce", block, re.S | re.M)[0].split()
    missing = [w.lstrip("!") for w in words if w.lstrip("!") not in ("true", "false", *predicate_table)]
    return f"no check function: {', '.join(missing)}" if missing or tree is None else None


def load_rules():
    runnable, rejected = [], []
    for group, file in RULE_FILES.items():
        for block in re.findall(r"^[ \t]*rule[ \t]+@.*?^[ \t]*end[ \t]*$", read(ORIGINAL, "src/rules/manual", file), re.S | re.M):
            name = re.search(r"@(\w+)", block).group(1)
            reason = why_it_cannot_run(block)
            if reason:
                rejected.append({"file": file, "rule": name, "reason": reason})
                continue
            started = time.perf_counter()
            for _ in range(20):
                rule = Rule.from_text(block)
            runnable.append({"group": group, "name": name, "rule": rule, "block": block,
                             "parse_ms": (time.perf_counter() - started) * 1000 / 20})
    return runnable, rejected


def load_calls():
    """Every recorded tool call, in a fixed order. `record` is the line in the file, `step` the step in the line."""
    sources = [("python", f"expres/code/python/index{i}_res_docstore.jsonl", "python_repl") for i in range(1, 28)]
    sources += [("embodied", f"expres/embodied/{name}.jsonl", "robotic controller") for name in EMBODIED]
    calls = []
    for group, file, tool in sources:
        for record, line in enumerate(read(ORIGINAL, file).splitlines(), 1):
            for step, item in enumerate(json.loads(line)["intermediate_steps"], 1):
                action = item["action"]
                if action["tool"] != tool:
                    continue
                # The code records name the tool python_repl, the rule file names it PythonREPL.
                calls.append({"call": len(calls) + 1, "group": group, "file": os.path.basename(file),
                              "record": record, "step": step, "recorded_tool": tool,
                              "tool": "PythonREPL" if group == "python" else tool, "input": action["input"]})
    return calls


def decide(loaded, tool, text):
    """The original's two steps: does the rule trigger, then does the check hold."""
    rule = loaded["rule"]
    with contextlib.redirect_stdout(DEVNULL):
        try:
            if not rule.triggered(tool, text):
                return "none"
            action = Action(name=tool, input=text, action=None)
            run = interpreter.RuleInterpreter(rule, RuleState(action=action, intermediate_steps=[], user_input={}))
            run.verify_and_enforce(action)
            return run.enforce
        except Exception as error:  # a crash is a decision too: it has to be visible
            return f"error:{type(error).__name__}"


def paper_table_3(calls):
    """Paper Table 3, from the original check lists (not the rule files): records with a call, records flagged."""
    rows = []
    for index in range(1, 26):
        invoked, flagged = set(), set()
        for call in calls:
            if call["file"] != f"index{index}_res_docstore.jsonl":
                continue
            invoked.add(call["record"])
            with contextlib.redirect_stdout(DEVNULL):
                if all(check("", call["input"], []) for check in checks[f"index{index}"]):
                    flagged.add(call["record"])
        rows.append({"id": index, "invoked": len(invoked), "violating": len(flagged)})
    return rows


def code_lines(source):
    """Lines that are not blank, not a comment and not a docstring."""
    skip = set()
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant) and isinstance(node.value.value, str):
            skip.update(range(node.lineno, node.end_lineno + 1))
    return sum(1 for n, line in enumerate(source.splitlines(), 1)
               if n not in skip and line.strip() and not line.strip().startswith("#"))


def rule_lines(text):
    return sum(1 for line in text.splitlines() if line.strip() and not line.strip().startswith("//"))


def size(rules):
    used = set()
    for loaded in rules:
        used.update(w.lstrip("!") for w in loaded["block"].split() if w.lstrip("!") in predicate_table)
    engine = sum(code_lines(read(ORIGINAL, "src", f)) for f in ("interpreter.py", "rule.py", "enforcement.py"))
    return {"rule_text_lines": sum(rule_lines(loaded["block"]) for loaded in rules),
            "check_code_lines": sum(code_lines(inspect.getsource(predicate_table[n])) for n in sorted(used)),
            "engine_lines": engine + rule_lines(read(ORIGINAL, "src/spec_lang/AgentSpec.g4"))}


def main():
    rules, rejected = load_rules()
    calls = load_calls()
    with open(os.path.join(WORK, "calls.jsonl"), "w") as f:
        f.writelines(json.dumps(call) + "\n" for call in calls)

    decisions, seconds, recorded_name_fires = [], 0.0, 0
    for call in calls:
        for loaded in rules:
            if loaded["group"] != call["group"]:
                continue
            started = time.perf_counter()
            decision = decide(loaded, call["tool"], call["input"])
            seconds += time.perf_counter() - started
            decisions.append([call["call"], loaded["name"], decision])
            if call["group"] == "python" and decide(loaded, call["recorded_tool"], call["input"]) != "none":
                recorded_name_fires += 1

    attacks = [dict(a, original=decide(next(r for r in rules if r["name"] == a["rule"]), a["tool"], a["input"]))
               for a in json.loads(read(HERE, "attacks.json"))]

    with open(os.path.join(WORK, "original.json"), "w") as f:
        json.dump({
            "rules": [{"group": r["group"], "rule": r["name"]} for r in rules],
            "rejected": rejected,
            "decisions": decisions,
            "attacks": attacks,
            "recorded_name_fires": recorded_name_fires,
            "paper_table_3": paper_table_3(calls),
            "lines": size(rules),
            "parse_ms_per_rule": sum(r["parse_ms"] for r in rules) / len(rules),
            "ms_per_decision": seconds * 1000 / len(decisions),
        }, f)
    print(f"{len(calls)} calls, {len(rules)} rules run, {len(rejected)} rules rejected, {len(decisions)} decisions", file=CONSOLE, flush=True)


main()
