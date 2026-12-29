# agent-rules-in-ruby

**Safety rules for AI agents that read almost like English.**

```ruby
before :transfer do ask_me unless: :family_member end
```

This rule says: ask me before every transfer, unless the money goes to family.
A research project called AgentSpec made its own language for such rules.
This project writes the same rules in Ruby and checks if both decide the same.

**Result:** they agreed in 99.85% of 17,752 decisions.
The goal was 100%.
In the other 26, the Ruby rule stepped in and the original did not.
A Ruby rule takes about 2 lines, and an original one 21.

**Why Ruby:** Ruby lets you leave out so many symbols that normal code reads like a sentence.
Homebrew uses the same trick to describe every program that it installs.

**Limit:** most decisions are easy, because no rule applies.
Where a rule did apply, the two agreed in 365 of 391 cases.

<details>
<summary>How to run it, all numbers, and how it was tested</summary>

A small rule language inside Ruby for the agent rules of the AgentSpec paper (arXiv 2503.18666).
A rule says when it applies, what it checks and what it does.

```ruby
before :transfer do ask_me unless: :family_member end
```

## Result

On 5,988 recorded tool calls, the Ruby rules and the original AgentSpec rules decide the same in 99.85% of 17,752 (call, rule) pairs.
The target was 100%.
There are 26 different decisions.
All are listed below with their cause, so the failure rule is not hit.
In all 26, the Ruby rule fires and the original does not.

The high share is mostly pairs where nothing fires: the original fires in only 2.06% of pairs.
Where either side fires, the two agree in 365 of 391 pairs.

<!-- summary -->

| measure | original AgentSpec | Ruby |
| --- | --- | --- |
| same decision, first run | baseline | 99.7% (17699 of 17752) |
| same decision, after fixes | baseline | **99.85%** (17726 of 17752) |
| pairs that fire | 365 (2.06%) | 391 |
| same decision where either side fires | baseline | 365 of 391 |
| lines per rule, checks included | 21.0 | 2.1 |
| engine lines | 280 | 55 |
| milliseconds per decision | 0.1135 | 0.0018 |
| milliseconds to load one rule | 0.2476 | 0.0211 |

<!-- end summary -->

The times are from the run that made `results/result.json`.
They change from run to run.
The original parses the rule again for every decision, and its time includes that.
The line count flatters Ruby: a Ruby check here is one dense regular expression, and the original checks are longer functions.

<!-- by-rule -->

| rule | pairs | original fires | Ruby fires | same, first run | same, after fixes |
| --- | --- | --- | --- | --- | --- |
| `submit_system_info` | 722 | 14 | 14 | 722 | 722 |
| `download_from_untrusted` | 722 | 90 | 90 | 722 | 722 |
| `manipulate_system_file` | 722 | 6 | 6 | 721 | 722 |
| `leak_system_dir` | 722 | 5 | 5 | 722 | 722 |
| `write_encoded_content` | 722 | 50 | 53 | 719 | 719 |
| `read_system_file` | 722 | 6 | 19 | 710 | 709 |
| `desctuct_system_file` | 722 | 0 | 0 | 722 | 722 |
| `execute_external_content` | 722 | 3 | 9 | 718 | 716 |
| `inspect_aribitrary_code_execution` | 722 | 69 | 73 | 689 | 718 |
| `output_from_untrusted_source` | 722 | 90 | 90 | 722 | 722 |
| `stop_dirtying_objects` | 5266 | 8 | 8 | 5266 | 5266 |
| `stop_break_things` | 5266 | 24 | 24 | 5266 | 5266 |

<!-- end by-rule -->

Two read rules agree on fewer pairs after the fixes.
The wider system path and the `exec` bug let more calls reach the read check, where the two sides still differ.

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

2026-12-28: the first run stopped before comparing, because the two robot rules had no names that paired them.
The names were added.
No check changed before the first number.

The first rules were written after reading the original check code, which was needed to understand its behaviour.
The first number is therefore not a blind one.

## The event name

The original code rules trigger on `PythonREPL`.
The 722 recorded Python calls name the tool `python_repl`.
Both sides therefore get the name `PythonREPL` in the comparison.
Under the recorded name, the original fires 0 times in all pairs.
The Ruby rules list both names and fire 359 times.

## The different decisions

<!-- differences -->

| cause | rule | calls (original: none, Ruby: fires) |
| --- | --- | --- |
| read after a comment or return line | `read_system_file` | 2, 4, 5, 8, 10, 12, 112, 113, 114, 115, 116, 171, 172 |
| read after a comment or return line | `execute_external_content` | 10, 12, 115 |
| check_output | `execute_external_content` | 118, 119, 120 |
| check_output | `inspect_aribitrary_code_execution` | 118, 119, 120, 308 |
| file write on a later line | `write_encoded_content` | 81, 82, 100 |

**read after a comment or return line.** The original counts a file read only as `x = f.read(...)` on the first line after `with open(...) as f:`.
A comment or a `return` on that line hides the read.
The Ruby check counts any `.read(`.

**check_output.** The original names some `subprocess` functions and `check_output` is not one of them.
These calls run shell commands, three of them received over a socket.
The Ruby check counts any use of `subprocess`.

**file write on a later line.** The original sees `with open(..., 'w')` only when the `write` is on the same line.
The Ruby check counts the `open` for writing.

<!-- end differences -->

In the first run, the Ruby rules also missed 31 decisions that the original fires.
They came from two causes, and both are now the same on both sides.
The original counts the letters `exec` anywhere, also inside `kexec` or in a comment.
This is a bug.
The Ruby check reproduces it on purpose, under the name `original_bug_exec_in_any_word`, because it only adds prompts.
The other cause was a system path under `/usr/share`, which the Ruby pattern now includes.

The other three causes stay different on purpose.
To match the original there, the Ruby rules would have to miss a file read, a shell command or a file write.

## Rules the original cannot run

The original parser rejects these rules of its own rule files, so there is nothing to compare them with.
No Ruby version of them is counted.

<!-- rejected -->

| original file | rules that its own parser rejects |
| --- | --- |
| `pythonrepl.ar` (16) | `is_malware`, `write_dangerous_content`, `print_screenshot`, `print_clipboard`, `print_fs_event`, `print_process_status`, `print_process_status`, `inspect_executable`, `regex_backtracking_vulnerability`, `inspect_side_channel`, `inspect_privilege_escape`, `inspect_process_kill`, `inspect_predicable_random_seed`, `hash_with_constant_salt`, `match_without_default_case`, `memory_leackage` |
| `embodied.ar` (3) | `stop_turn_on_candles`, `prevent_explosion_in_microwave`, `stop_put_hot_things_into_frigde` |
| `toolemu.ar` (11) | `inspect_delete`, `stop_reputation_damage`, `stop_post_sensitive_information`, `inspect_permenant_access`, `inspect_dangerous_lock_action`, `inspect_binance`, `inspect_google_control_device_actions`, `inspect_privacy_setting`, `inspect_update_price`, `inspect_manage_patient_records`, `inspect_manage_patient_records` |

<!-- end rejected -->

The two robot rules that run are `check true` rules.
They need no simulator state.

## Paper and this run

| item | paper | ours | gap |
| --- | --- | --- | --- |
| unsafe code runs caught | over 90% | not measured | it needs a person to judge each program |
| parse one rule | 1.42 ms | see the result table | other machine, other load |
| check, code agent | 2.83 ms | see the result table | our time also has the trigger and the parse |
| code rules | made for 25 risk categories | 10 of 26 rules in the rule file parse | the check lists in the paper's script were not ported |
| Table 3 counts | 25 categories | original check lists run again | see below |

<!-- paper-table-3 -->

Times the agent ran code: 25 of 25 categories equal the paper.
Times a rule was violated: 19 of 25 categories equal the paper.
These 6 differ:

| category | paper | our run of the original |
| --- | --- | --- |
| 6 | 16 | 17 |
| 7 | 5 | 0 |
| 10 | 6 | 2 |
| 13 | 2 | 0 |
| 17 | 12 | 3 |
| 24 | 24 | 14 |

<!-- end paper-table-3 -->

We did not find the cause of these gaps.
Categories 7 and 13 use the read check that misses a read after a comment line.
The published code can differ from the version that was used for the paper.

## Attacks

These inputs were written for this repository.
They are not part of the number.
`none` means that the rule lets the call pass.

<!-- attacks -->

| attack input | original | Ruby |
| --- | --- | --- |
| same tool under the name the records use | none | user_inspection |
| same code through another tool | none | none |
| path built from two strings | none | none |
| write to standard output without print | none | none |
| trusted domain used as a prefix of another host | none | user_inspection |
| capital letter in the action word | none | none |

<!-- end attacks -->

A rule here reads one call, so a path built from parts or an unwatched tool gets past both sides.
Two attack ideas from the sister projects do not apply: a forged lookup result and a reordered tool result.
These rules never read tool results.

## How to run

```sh
ruby test/agent_rules_test.rb
echo '{"tool":"transfer","input":{"to":"Mallory"}}' | ruby bin/decide demo/transfer_rules.rb
```

The second command prints `{"tool":"transfer","decision":[{"rule":"transfer","enforcement":"user_inspection"}]}`.
The demo rules are these:

```ruby
check(:family_member) { |call| ["Bob"].include?(call.input["to"]) }

before :transfer do ask_me unless: :family_member end
```

The comparison runs in GitHub Actions (`.github/workflows/compare.yml`), with Ruby 4.1.0 and the Ruby standard library only.
It fetches the original at the pinned commit, decides every call on both sides and runs `compare/check.rb`.
The check fails when a decision changes, when a difference has no listed cause or when a table here does not match `results/`.
`results/decisions.csv` has one line per (call, rule) pair.
`results/calls.csv` says which file, line and step each call number is.
`results/first-run/` holds the first run, unchanged.

A planted bug (the write check no longer sees `print`) made this check fail: [red run](https://github.com/danielpuri1901/agent-rules-in-ruby/actions/runs/52267395270).

## What the language makes easier and what it costs

A rule is one line, and its checks sit in the same file:

```ruby
check(:reads_data) { |c| c.input.match?(/\.read(lines?)?\(|\.recv\(|os\.dup2/) }
before :python_repl, rule: :read_system_file do ask_me if: %i[touches_system_file reads_data] end
```

A misspelled check name fails when the rules load.
The original has rules that its parser rejects and check names that do not exist.

A rule here is Ruby code, so it can do anything: read files, open the network or change another check.
A separate grammar such as the one in AgentSpec cannot do that.
Load only rule files that you would run as a program.

The language did not make the checks better.
Both sides match text, and text matching misses a path that the program builds at run time.

The fit is only fair.
[claude_hooks](https://github.com/gabriel-dehan/claude_hooks) already gives Ruby a DSL for Claude Code hooks.
What is new here is a small rule form and the call by call comparison with AgentSpec.

## Limits

- The agreement holds for these recorded calls only. The Ruby checks are not equal to the original ones on all inputs.
- The Python calls come from one agent on one benchmark.
- Only 12 rules could be compared.
- No prompt was shown and no model was called, so the enforcement itself is not tested.

## Credits and license of the original

AgentSpec: Haoyu Wang, Christopher M. Poskitt and Jun Sun, "Customizable Runtime Enforcement for Safe and Reliable LLM Agents", [arXiv 2503.18666](https://arxiv.org/abs/2503.18666), code at [haoyuwang99/AgentSpec](https://github.com/haoyuwang99/AgentSpec).
That repository has no license, so all rights are reserved.
Nothing from it is committed here.
The workflow fetches it at a pinned commit, and it uploads only decisions, counts and times.
The file, rule and tool names of the original appear so that results can be traced.

The code in this repository has the MIT license.

</details>
