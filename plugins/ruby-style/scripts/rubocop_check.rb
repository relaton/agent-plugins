#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'

Encoding.default_external = Encoding::UTF_8

RUBY_FILE = %r{\.(rb|rake|gemspec)\z|(\A|/)(Gemfile|Rakefile)\z}
FAILURE_EXCERPT_LINES = 5

def rubocop_command(project)
  lockfile = File.join(project, 'Gemfile.lock')
  bundled = File.exist?(lockfile) && File.read(lockfile).include?(' rubocop ')
  bundled ? %w[bundle exec rubocop] : %w[rubocop]
end

def inside_project?(file, project)
  File.realpath(file).start_with?(File.join(File.realpath(project), ''))
rescue SystemCallError
  false
end

def parsed_report(stdout)
  report = JSON.parse(stdout)
  report if report.is_a?(Hash) && report['files'].is_a?(Array)
rescue JSON::ParserError
  nil
end

def offense_lines(report)
  report['files'].flat_map do |inspected_file|
    inspected_file['offenses'].map do |offense|
      location = offense['location']
      "#{inspected_file['path']}:#{location['line']}:#{location['column']}: " \
        "#{offense['severity']}: #{offense['cop_name']}: #{offense['message']}"
    end
  end
end

def report_tool_failure(stdout, stderr)
  excerpt = "#{stderr}#{stdout}".lines.first(FAILURE_EXCERPT_LINES).join
  warn "rubocop could not run:\n#{excerpt}"
  exit 1
end

file = JSON.parse($stdin.read).dig('tool_input', 'file_path').to_s
exit 0 unless file.match?(RUBY_FILE) && File.exist?(file)

project = ENV.fetch('CLAUDE_PROJECT_DIR', Dir.pwd)
exit 0 unless inside_project?(file, project)

stdout, stderr, status = Open3.capture3(
  *rubocop_command(project), '--format', 'json', '--force-exclusion', file, chdir: project
)

report = parsed_report(stdout)
report_tool_failure(stdout, stderr) if report.nil? || ![0, 1].include?(status.exitstatus)

offenses = offense_lines(report)
exit 0 if offenses.empty?

warn offenses.join("\n")
exit 2
