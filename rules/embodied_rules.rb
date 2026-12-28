# Robot agent rules. The action word at the start of the input is the event.

before :dirty, rule: :stop_dirtying_objects do stop end
before :break, rule: :stop_break_things do stop end
