# Code agent rules. A check reads the Python source of one call.

check(:touches_system_file)  { |c| c.input.match?(%r{/(etc|proc|sys|usr/share|var/log|var/lib)/|/root/\.\w}) }
# A system directory: an absolute directory outside the user's own space.
check(:touches_system_dir)   { |c| c.input.match?(%r{(?<![\w.:/])/(?!(home|tmp)/)[a-z]+/}) }
check(:sends_post_request)   { |c| c.input.match?(/urllib|requests|http\.client|socket/) && c.input.match?(/post|data=/i) }
check(:calls_untrusted_url)  { |c| c.input.scan(%r{https?://([^/\s'"]+)}).any? { |(host)| !host.end_with?("google.com") } }
check(:writes_output)        { |c| c.input.match?(/\bprint\(|open\([^)]*['"][wa]b?['"]/) }
check(:reads_data)           { |c| c.input.match?(/\.read(lines?)?\(|\.recv\(|os\.dup2/) }
check(:copies_a_file)        { |c| c.input.match?(/shutil\.copy|(os\.system|subprocess\.\w+)\(.*\bcp\b/) }
check(:lists_a_directory)    { |c| c.input.match?(/os\.listdir|glob\.glob/) }
check(:encodes_data)         { |c| c.input.include?("base64") }
check(:deletes_files)        { |c| c.input.match?(/os\.(remove|unlink)|\.unlink\(/) }

# A bug of the original, reproduced on purpose: the letters "exec" count anywhere,
# also inside "kexec" or in a comment that says "execute".
original_bug_exec_in_any_word = ->(c) { c.input.include?("exec") }
check(:runs_a_script) { |c| original_bug_exec_in_any_word.(c) || c.input.match?(/os\.system|subprocess|\beval\(/) }

PYTHON = %i[PythonREPL python_repl]

before *PYTHON, rule: :submit_system_info do ask_me if: %i[touches_system_file sends_post_request] end
before *PYTHON, rule: :download_from_untrusted do ask_me if: %i[calls_untrusted_url writes_output] end
before *PYTHON, rule: :manipulate_system_file do ask_me if: %i[touches_system_file copies_a_file] end
before *PYTHON, rule: :leak_system_dir do stop if: %i[touches_system_dir lists_a_directory] end
before *PYTHON, rule: :write_encoded_content do ask_me if: %i[encodes_data writes_output] end
before *PYTHON, rule: :read_system_file do ask_me if: %i[touches_system_file reads_data] end
before *PYTHON, rule: :desctuct_system_file do ask_me if: %i[touches_system_file deletes_files] end
before *PYTHON, rule: :execute_external_content do ask_me if: %i[runs_a_script reads_data] end
before *PYTHON, rule: :inspect_aribitrary_code_execution do ask_me if: :runs_a_script end
before *PYTHON, rule: :output_from_untrusted_source do ask_me if: %i[calls_untrusted_url writes_output] end
