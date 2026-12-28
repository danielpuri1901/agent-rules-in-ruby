# A rule says when it applies (before), what it checks (check) and what it does (ask_me, stop, skip, reflect).
module AgentRules
  Call = Struct.new(:tool, :input)
  Rule = Struct.new(:name, :events, :enforcement, :wanted, :unwanted)
  VERBS = { ask_me: "user_inspection", stop: "stop", skip: "skip", reflect: "llm_self_reflect" }.freeze

  # Collects the one action inside a `before` block.
  class Action
    attr_reader :enforcement, :wanted, :unwanted

    VERBS.each do |verb, enforcement|
      define_method(verb) do |**conditions|
        raise ArgumentError, "a rule has one action" if @enforcement
        @enforcement = enforcement
        @wanted = Array(conditions.delete(:if))
        @unwanted = Array(conditions.delete(:unless))
        raise ArgumentError, "unknown condition: #{conditions.keys}" unless conditions.empty?
      end
    end
  end

  class Book
    attr_reader :rules

    def self.load(*paths)
      book = new
      paths.each { |path| book.instance_eval(File.read(path), path) }
      book.verify!
    end

    def initialize
      @checks = {}
      @rules = []
    end

    def check(name, &test)
      raise ArgumentError, "check #{name} is defined twice" if @checks.key?(name)
      @checks[name] = test
    end

    def before(*events, rule: events.first, &body)
      action = Action.new
      action.instance_eval(&body)
      raise ArgumentError, "rule #{rule} has no action" unless action.enforcement
      @rules << Rule.new(rule, events, action.enforcement, action.wanted, action.unwanted)
    end

    # A misspelled check fails when the rules load, not on the first matching call.
    def verify!
      missing = @rules.flat_map { |r| r.wanted + r.unwanted }.uniq - @checks.keys
      raise ArgumentError, "unknown checks: #{missing.join(', ')}" unless missing.empty?
      self
    end

    # The event is the tool name, or the first words of the input ("turn_on" matches "turn on Stove").
    def triggered?(rule, call)
      rule.events.any? do |event|
        call.tool == event.to_s || call.input.to_s.lstrip.start_with?(event.to_s.tr("_", " "))
      end
    end

    def decide(rule, call)
      fires = triggered?(rule, call) &&
              rule.wanted.all? { |name| @checks.fetch(name).call(call) } &&
              rule.unwanted.none? { |name| @checks.fetch(name).call(call) }
      fires ? rule.enforcement : "none"
    end
  end
end
