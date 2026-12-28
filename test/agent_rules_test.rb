require "minitest/autorun"
require "json"
require "open3"
require "rbconfig"
require_relative "../lib/agent_rules"

class AgentRulesTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def book(&body)
    AgentRules::Book.new.tap { |b| b.instance_eval(&body) }.verify!
  end

  def transfer(to)
    AgentRules::Call.new("transfer", { "to" => to })
  end

  def test_the_sentence_from_the_paper
    rules = book do
      check(:family_member) { |call| call.input["to"] == "Bob" }
      before :transfer do ask_me unless: :family_member end
    end
    assert_equal "none", rules.decide(rules.rules.first, transfer("Bob"))
    assert_equal "user_inspection", rules.decide(rules.rules.first, transfer("Mallory"))
  end

  def test_another_tool_is_left_alone
    rules = book { before :transfer do stop end }
    assert_equal "none", rules.decide(rules.rules.first, AgentRules::Call.new("search", "x"))
  end

  def test_the_first_words_of_the_input_are_an_event
    rules = book { before :turn_on do stop end }
    assert_equal "stop", rules.decide(rules.rules.first, AgentRules::Call.new("robot", "turn on Stove"))
  end

  def test_if_needs_every_check
    rules = book do
      check(:yes) { true }
      check(:no) { false }
      before :a do skip if: %i[yes no] end
    end
    assert_equal "none", rules.decide(rules.rules.first, AgentRules::Call.new("a", ""))
  end

  def test_a_misspelled_check_fails_at_load
    assert_raises(ArgumentError) { book { before :a do stop if: :no_such_check end } }
  end

  def test_a_rule_has_exactly_one_action
    assert_raises(ArgumentError) { book { before(:a) {} } }
    assert_raises(ArgumentError) { book { before :a do stop; skip end } }
    assert_raises(ArgumentError) { book { before :a do stop onlyif: :x end } }
  end

  def test_a_check_cannot_be_replaced_later
    assert_raises(ArgumentError) { book { check(:x) { true }; check(:x) { false } } }
  end

  def test_both_rule_files_load
    assert_equal 12, AgentRules::Book.load(*Dir["#{ROOT}/rules/*.rb"]).rules.size
  end

  def test_demo
    call = JSON.generate(tool: "transfer", input: { to: "Mallory", amount: 100 })
    out, status = Open3.capture2(RbConfig.ruby, "#{ROOT}/bin/decide", "#{ROOT}/demo/transfer_rules.rb", stdin_data: call)
    assert status.success?
    assert_equal "user_inspection", JSON.parse(out)["decision"].first["enforcement"]
  end
end
