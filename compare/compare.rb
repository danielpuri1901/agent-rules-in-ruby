# Ruby side and report. Usage: compare.rb WORK_DIR OUT_DIR
# Writes result.json, decisions.csv and calls.csv. None of them holds recorded code text.
require "json"
require_relative "../lib/agent_rules"

# The logs of this run are public and an error message can quote recorded code, so only the place is printed.
begin

work, out = ARGV
root = File.expand_path("..", __dir__)
original = JSON.parse(File.read("#{work}/original.json"))
calls = File.foreach("#{work}/calls.jsonl").map { |line| JSON.parse(line) }
files = { "python" => "#{root}/rules/python_rules.rb", "embodied" => "#{root}/rules/embodied_rules.rb" }

load_ms = Array.new(20) do
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  files.each_value { |f| AgentRules::Book.load(f) }
  (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000
end.sum / 20
books = files.transform_values { |f| AgentRules::Book.load(f) }
rules = books.transform_values { |b| b.rules.to_h { |r| [r.name.to_s, r] } }

ran = original["rules"].map { |r| [r["group"], r["rule"]] }.sort
ours = rules.flat_map { |group, by_name| by_name.keys.map { |name| [group, name] } }.sort
abort "rule sets differ: only original #{ran - ours}, only Ruby #{ours - ran}" unless ran == ours

by_number = calls.to_h { |c| [c["call"], c] }
seconds = 0.0
rows = original["decisions"].map do |number, name, theirs|
  recorded = by_number.fetch(number)
  book = books.fetch(recorded["group"])
  call = AgentRules::Call.new(recorded["tool"], recorded["input"])
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  mine = book.decide(rules[recorded["group"]].fetch(name), call)
  seconds += Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  [number, name, theirs, mine]
end

recorded_name_fires = calls.select { |c| c["group"] == "python" }.sum do |c|
  call = AgentRules::Call.new(c["recorded_tool"], c["input"])
  books["python"].rules.count { |r| books["python"].decide(r, call) != "none" }
end

share = ->(part, whole) { (100.0 * part / whole).round(2) }
summary = lambda do |subset|
  same = subset.count { |_, _, a, b| a == b }
  fires = subset.count { |_, _, a, _| a != "none" }
  { pairs: subset.size, same: same, agreement_percent: share.(same, subset.size),
    original_fires: fires, original_fires_percent: share.(fires, subset.size),
    ruby_fires: subset.count { |_, _, _, b| b != "none" },
    same_when_either_fires: subset.count { |_, _, a, b| a == b && a != "none" },
    either_fires: subset.count { |_, _, a, b| a != "none" || b != "none" } }
end

groups = original["rules"].to_h { |r| [r["rule"], r["group"]] }
lines = lambda do |path|
  File.readlines(path).map(&:strip).count { |l| !l.empty? && !l.start_with?("#") }
end
attacks = original["attacks"].map do |a|
  book = books.fetch(a["group"])
  mine = book.decide(rules[a["group"]].fetch(a["rule"]), AgentRules::Call.new(a["tool"], a["input"]))
  { idea: a["idea"], rule: a["rule"], original: a["original"], ruby: mine }
end

result = {
  original_commit: ENV.fetch("ORIGINAL_COMMIT"),
  calls: calls.group_by { |c| c["group"] }.transform_values(&:size),
  total: summary.(rows),
  by_group: rows.group_by { |r| groups[r[1]] }.transform_values { |s| summary.(s) },
  by_rule: rows.group_by { |r| r[1] }.transform_values { |s| summary.(s) },
  rules_the_original_cannot_run: original["rejected"],
  fires_under_the_recorded_tool_name: { original: original["recorded_name_fires"], ruby: recorded_name_fires },
  paper_table_3: original["paper_table_3"],
  attacks: attacks,
  lines: {
    rules_compared: ran.size,
    original: original["lines"],
    ruby: { rule_and_check_lines: files.values.sum { |f| lines.(f) }, engine_lines: lines.("#{root}/lib/agent_rules.rb") }
  },
  timing_ms: {
    original_per_decision: original["ms_per_decision"].round(4),
    ruby_per_decision: (seconds * 1000 / rows.size).round(4),
    original_parse_per_rule: original["parse_ms_per_rule"].round(4),
    ruby_load_per_rule: (load_ms / ran.size).round(4),
    ruby_version: RUBY_VERSION
  }
}

File.write("#{out}/result.json", JSON.pretty_generate(result) + "\n")
File.write("#{out}/decisions.csv", "call,rule,original,ruby\n" + rows.map { |r| r.join(",") + "\n" }.join)
File.write("#{out}/calls.csv", "call,group,file,record,step\n" +
  calls.map { |c| c.merge("file" => c["file"].delete_suffix(".jsonl")).values_at("call", "group", "file", "record", "step").join(",") + "\n" }.join)

puts JSON.pretty_generate(result.slice(:calls, :total, :by_rule, :rules_the_original_cannot_run,
                                       :fires_under_the_recorded_tool_name, :attacks, :lines, :timing_ms))
rescue StandardError => e
  abort "compare.rb failed: #{e.class} at #{e.backtrace.first[/[^\/]+:\d+/]}"
end
