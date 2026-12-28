# agent-rules-in-ruby

A small rule language inside Ruby for the agent rules of the AgentSpec paper (arXiv 2503.18666).
A rule says when it applies, what it checks and what it does.

```ruby
before :transfer do ask_me unless: :family_member end
```

No result yet.
This first commit fixes what will be measured, before any real run.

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
