# frozen_string_literal: true

require 'rbconfig'

module HookCoverage
  COVERAGE_ROOT = File.expand_path('../../coverage', __dir__)
  PARTS_DIR = File.join(COVERAGE_ROOT, 'parts')
  NODE_COVERAGE_DIR = File.join(COVERAGE_ROOT, 'node-v8')
  PLUGINS_DIR = File.expand_path('../../plugins', __dir__)
  COVERAGE_SCRIPTS_DIR = File.expand_path('../coverage', __dir__)
  MINIMUM_BASH_VERSION = Gem::Version.new('4.1')

  module_function

  def enabled?
    ENV['COVERAGE'] == '1'
  end

  def prepare
    FileUtils.rm_rf(COVERAGE_ROOT)
    FileUtils.mkdir_p([PARTS_DIR, NODE_COVERAGE_DIR])
    warn "Bash coverage is off: #{bash_path} is older than bash #{MINIMUM_BASH_VERSION}." unless bash_measurable?
  end

  def report
    return if system(RbConfig.ruby, File.join(COVERAGE_SCRIPTS_DIR, 'report.rb'))

    warn 'The coverage report failed. The spec results are not affected.'
  end

  def instrument(command, environment)
    case File.extname(command.first)
    when '.rb' then [command, environment.merge(ruby_environment)]
    when '.mjs' then [command, environment.merge('NODE_V8_COVERAGE' => NODE_COVERAGE_DIR)]
    when '.sh' then [bash_command(command), environment]
    else [command, environment]
    end
  end

  def ruby_environment
    host_rubyopt = defined?(Bundler) ? Bundler.original_env['RUBYOPT'] : ENV.fetch('RUBYOPT', nil)
    { 'RUBYOPT' => [host_rubyopt, "-r#{File.join(COVERAGE_SCRIPTS_DIR, 'ruby_hook_coverage.rb')}"].compact.join(' '),
      'HOOK_COVERAGE_PLUGINS_DIR' => PLUGINS_DIR, 'HOOK_COVERAGE_PARTS_DIR' => PARTS_DIR }
  end

  def bash_command(command)
    return command unless bash_measurable?

    load_path_options = $LOAD_PATH.flat_map { |directory| ['-I', directory.to_s] }
    [RbConfig.ruby, *load_path_options, File.join(COVERAGE_SCRIPTS_DIR, 'bash_hook_coverage.rb'), PARTS_DIR, *command]
  end

  def bash_measurable?
    return @bash_measurable if defined?(@bash_measurable)

    version = IO.popen([bash_path, '-c', 'echo "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"'], &:read).strip
    @bash_measurable = Gem::Version.new(version) >= MINIMUM_BASH_VERSION
  end

  def bash_path
    ENV.fetch('BASHCOV_BASH_PATH', '').empty? ? '/bin/bash' : ENV.fetch('BASHCOV_BASH_PATH')
  end
end
