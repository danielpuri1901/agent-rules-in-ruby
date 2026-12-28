# agent-rules-in-ruby

Work in progress, no results yet.

A small rule language inside Ruby for the agent rules of the AgentSpec paper (arXiv 2503.18666).
A rule says when it applies, what it checks and what it does.

```ruby
before :transfer do ask_me unless: :family_member end
```

The original interpreter has not run, so no agreement number, line count or time exists.
The number, baseline and failure rule below are unchanged from the first commit.

## The number

Share of (recorded call, rule) pairs where the Ruby rule and the original AgentSpec rule decide the same.
Target: 100%.

A decision is "does the rule fire, and which enforcement".
No prompt is shown, no input is given and no model is called.

Shown next to it:

- The share of pairs where the original fires.
  A high agreement means little if the rules almost never fire.
- Lines per rule on both sides.
  We count lines that are not blank, not a comment and not a docstring.
  Both sides include the rule text and the check code that the compared rules use.
  Both sides exclude the engine, which is reported separately.
- Milliseconds per decision on both sides, measured on the same GitHub Actions runner.

## Baseline

The original rule files, run by their own interpreter (haoyuwang99/AgentSpec at commit `e6fa3902e2cfb9681f454b355691b771f70543f8`).

## Failure rule

The result fails if any different decision is not explained in this README, call by call or by cause.

## Method

1. GitHub Actions fetches the original repository at the pinned commit.
2. It extracts the recorded tool calls into a temporary file.
3. The original interpreter and the Ruby rules each decide every call with every rule the original can run.
4. Rules that the original cannot run are listed, not hidden.
5. The Ruby rules are first written from the rule names, descriptions and behaviour.
   That first agreement number is committed.
   Then the differences are traced to a cause and fixed or explained.
   Both numbers are published.

The original repository has no license.
This repository therefore contains none of its rule files, check code, pattern lists or recorded calls.

## What works now

The rule language (`lib/agent_rules.rb`), twelve rules, a demo and nine tests.
The tests pass on a local Ruby 2.6.10.
They have not run on Ruby 4.1.0, the version the workflow uses.

```sh
ruby test/agent_rules_test.rb
echo '{"tool":"transfer","input":{"to":"Mallory"}}' | ruby bin/decide demo/transfer_rules.rb
```

The second command prints `{"tool":"transfer","decision":[{"rule":"transfer","enforcement":"user_inspection"}]}`.
The rules for that demo are three lines:

```ruby
check(:family_member) { |call| ["Bob"].include?(call.input["to"]) }

before :transfer do ask_me unless: :family_member end
```

The harness that compares both sides is written but has never run: `compare/run_original.py`, `compare/compare.rb` and `.github/workflows/compare.yml`.

## Found by reading the original code, not yet run

- The code rule file triggers on `PythonREPL`.
  The 722 recorded Python calls name the tool `python_repl`.
  The matcher in `src/rule.py` compares the two names exactly or looks at the first words of the input, so these rules should not fire on the recorded calls as they are.
  The comparison therefore gives the original the name `PythonREPL`.
- Several rules use a check name that the grammar does not list, or a trigger form that it cannot parse.
  The harness lists each such rule with the parser message.

## What the language makes easier and what it costs

A check and the rule that uses it sit in one Ruby file.
A misspelled check name fails when the rules load.

A rule here is Ruby code, so it can do anything: read files, open the network or change another check.
A separate grammar such as the one in AgentSpec cannot do that.
Load only rule files that you would run as a program.

The fit is only fair.
[claude_hooks](https://github.com/gabriel-dehan/claude_hooks) already gives Ruby a DSL for Claude Code hooks.
This project adds a small rule form and, once it can run, a call by call comparison with AgentSpec.

## Credits and license of the original

AgentSpec: Haoyu Wang, Christopher M. Poskitt and Jun Sun, "Customizable Runtime Enforcement for Safe and Reliable LLM Agents", [arXiv 2503.18666](https://arxiv.org/abs/2503.18666), code at [haoyuwang99/AgentSpec](https://github.com/haoyuwang99/AgentSpec).
That repository has no license, so all rights are reserved.
Nothing from it is committed here.
The workflow fetches it at a pinned commit, and it uploads only decisions, counts and times.

The code in this repository has the MIT license.
