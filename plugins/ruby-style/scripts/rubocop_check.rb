#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'

Encoding.default_external = Encoding::UTF_8

RUBY_FILE = %r{\.(rb|rake|gemspec)\z|(\A|/)(Gemfile|Rakefile)\z}

file = JSON.parse($stdin.read).dig('tool_input', 'file_path').to_s
exit 0 unless file.match?(RUBY_FILE) && File.exist?(file)

project = ENV.fetch('CLAUDE_PROJECT_DIR', Dir.pwd)
lockfile = File.join(project, 'Gemfile.lock')
bundled = File.exist?(lockfile) && File.read(lockfile).include?(' rubocop ')
command = bundled ? %w[bundle exec rubocop] : %w[rubocop]

output, status = Open3.capture2e(*command, '--format', 'simple', '--force-exclusion', file, chdir: project)
exit 0 if status.success?

warn output
exit 2
