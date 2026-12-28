check(:family_member) { |call| ["Bob"].include?(call.input["to"]) }

before :transfer do ask_me unless: :family_member end
