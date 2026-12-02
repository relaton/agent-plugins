# frozen_string_literal: true

require 'json'
require 'open3'
require 'tmpdir'
require 'fileutils'

Encoding.default_external = Encoding::UTF_8

Dir[File.join(__dir__, 'support', '**', '*.rb')].each { |support_file| require support_file }

RSpec.configure do |config|
  config.disable_monkey_patching!
  config.order = :random
  config.include HookScript

  if HookCoverage.enabled?
    config.before(:suite) { HookCoverage.prepare }
    config.after(:suite) { HookCoverage.report }
  end
end
