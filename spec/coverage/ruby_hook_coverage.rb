# frozen_string_literal: true

require 'coverage'
require 'json'

plugins_dir = ENV.fetch('HOOK_COVERAGE_PLUGINS_DIR', nil)
parts_dir = ENV.fetch('HOOK_COVERAGE_PARTS_DIR', nil)

if plugins_dir && parts_dir && File.expand_path($PROGRAM_NAME).start_with?(plugins_dir)
  Coverage.start(lines: true)

  at_exit do
    run_name = "ruby #{Process.pid} #{Process.clock_gettime(Process::CLOCK_REALTIME, :nanosecond)}"
    plugin_coverage = Coverage.result.select { |path, _lines| path.start_with?(plugins_dir) }
    part_file = File.join(parts_dir, "#{run_name.tr(' ', '-')}.json")
    if Dir.exist?(parts_dir)
      File.write(part_file, JSON.generate(run_name => { coverage: plugin_coverage, timestamp: Time.now.to_i }))
    end
  end
end
