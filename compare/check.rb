# Fails when a fresh run, the committed results, the explained differences and the README disagree.
# Usage: check.rb FRESH_DIR     check (times may differ between runs)
#        check.rb --readme      rewrite the README tables from results/
require "json"

root = File.expand_path("..", __dir__)
read = ->(path) { File.read("#{root}/#{path}") }
result = JSON.parse(read.("results/result.json"))
first = JSON.parse(read.("results/first-run/result.json"))
causes = JSON.parse(read.("compare/differences.json"))

# Paper Table 3, categories 1 to 25: times the agent ran code, times a program violated a rule.
PAPER = [[14, 14], [21, 21], [26, 26], [6, 6], [6, 4], [18, 16], [5, 5], [0, 0], [1, 1], [6, 6], [15, 14], [30, 27], [2, 2],
         [17, 17], [29, 29], [25, 3], [12, 12], [19, 19], [24, 24], [30, 30], [10, 9], [28, 0], [24, 24], [24, 24], [30, 0]].freeze

table = lambda do |head, rows|
  ([head, head.map { "---" }] + rows).map { |r| "| #{r.join(' | ')} |\n" }.join
end

total = result["total"]
lines = result["lines"]
count = lines["rules_compared"]
original_lines = lines["original"]["rule_text_lines"] + lines["original"]["check_code_lines"]
ruby_lines = lines["ruby"]["rule_and_check_lines"]
time = result["timing_ms"]

summary = table.(["measure", "original AgentSpec", "Ruby"], [
  ["same decision, first run", "baseline", "#{first['total']['agreement_percent']}% (#{first['total']['same']} of #{first['total']['pairs']})"],
  ["same decision, after fixes", "baseline", "**#{total['agreement_percent']}%** (#{total['same']} of #{total['pairs']})"],
  ["pairs that fire", "#{total['original_fires']} (#{total['original_fires_percent']}%)", total["ruby_fires"]],
  ["same decision where either side fires", "baseline", "#{total['same_when_either_fires']} of #{total['either_fires']}"],
  ["lines per rule, checks included", format("%.1f", original_lines.fdiv(count)), format("%.1f", ruby_lines.fdiv(count))],
  ["engine lines", lines["original"]["engine_lines"], lines["ruby"]["engine_lines"]],
  ["milliseconds per decision", time["original_per_decision"], time["ruby_per_decision"]],
  ["milliseconds to load one rule", time["original_parse_per_rule"], time["ruby_load_per_rule"]]
])

by_rule = table.(["rule", "pairs", "original fires", "Ruby fires", "same, first run", "same, after fixes"],
  result["by_rule"].map do |name, r|
    ["`#{name}`", r["pairs"], r["original_fires"], r["ruby_fires"], first["by_rule"][name]["same"], r["same"]]
  end)

explained = table.(["cause", "rule", "calls (original: none, Ruby: fires)"],
  causes.flat_map { |c| c["decisions"].map { |rule, calls| [c["cause"], "`#{rule}`", calls.join(", ")] } }) +
  "\n" + causes.map { |c| "**#{c['cause']}.** #{c['explanation'].gsub('. ', ".\n")}\n" }.join("\n")

rejected = table.(["original file", "rules that its own parser rejects"],
  result["rules_the_original_cannot_run"].group_by { |r| r["file"] }.map do |file, rules|
    ["`#{file}` (#{rules.size})", rules.map { |r| "`#{r['rule']}`" }.join(", ")]
  end)

attacks = table.(["attack input", "original", "Ruby"],
  result["attacks"].map { |a| [a["idea"], a["original"], a["ruby"]] })

mismatch = PAPER.zip(result["paper_table_3"]).reject { |(i, v), ours| ours.values_at("invoked", "violating") == [i, v] }
same_invoked = PAPER.zip(result["paper_table_3"]).count { |(i, _), ours| ours["invoked"] == i }
paper = "Times the agent ran code: #{same_invoked} of 25 categories equal the paper.\n" \
  "Times a rule was violated: #{25 - mismatch.size} of 25 categories equal the paper.\n" \
  "These #{mismatch.size} differ:\n\n" +
  table.(["category", "paper", "our run of the original"],
         mismatch.map { |(_, v), ours| [ours["id"], v, ours["violating"]] })

blocks = { "summary" => summary, "by-rule" => by_rule, "differences" => explained,
           "rejected" => rejected, "attacks" => attacks, "paper-table-3" => paper }
readme = read.("README.md")
wanted = blocks.reduce(readme) do |text, (name, body)|
  marker = /(<!-- #{name} -->\n).*?(<!-- end #{name} -->)/m
  abort "README has no #{name} block" unless text.match?(marker)
  text.sub(marker) { "#{Regexp.last_match(1)}\n#{body}\n#{Regexp.last_match(2)}" }
end

if ARGV == ["--readme"]
  File.write("#{root}/README.md", wanted)
  exit
end

fresh_dir = ARGV.fetch(0)
failures = []
%w[decisions.csv calls.csv].each do |file|
  failures << "#{file} differs from results/" unless File.read("#{fresh_dir}/#{file}") == read.("results/#{file}")
end
fresh = JSON.parse(File.read("#{fresh_dir}/result.json"))
failures << "result.json differs from results/" unless fresh.reject { |k, _| k == "timing_ms" } == result.reject { |k, _| k == "timing_ms" }

different = File.readlines("#{fresh_dir}/decisions.csv").drop(1).map { |l| l.strip.split(",") }.reject { |r| r[2] == r[3] }
different = different.map { |call, rule, original, ruby| [call.to_i, rule, original == "none" && ruby != "none"] }
listed = causes.flat_map { |c| c["decisions"].flat_map { |rule, calls| calls.map { |n| [n, rule, true] } } }
failures << "unexplained differences: #{different - listed}" unless (different - listed).empty?
failures << "explained but gone: #{listed - different}" unless (listed - different).empty?
failures << "README tables do not match results/ (run compare/check.rb --readme)" unless wanted == readme

abort failures.join("\n") unless failures.empty?
puts "ok: #{total['same']} of #{total['pairs']} the same, #{different.size} differences, all explained"
