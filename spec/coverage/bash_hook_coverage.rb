# frozen_string_literal: true

require 'json'
require 'bashcov'
require 'bashcov/runner'

parts_dir, script, *script_arguments = ARGV

Bashcov.parse_options!(['--skip-uncovered', '--', script, *script_arguments])
runner = Bashcov::Runner.new(Bashcov.command)
status = runner.run

run_name = "bash #{Process.pid} #{Process.clock_gettime(Process::CLOCK_REALTIME, :nanosecond)}"
File.write(File.join(parts_dir, "#{run_name.tr(' ', '-')}.json"),
           JSON.generate(run_name => { coverage: runner.result, timestamp: Time.now.to_i }))

exit(status.exitstatus || (128 + status.termsig))
