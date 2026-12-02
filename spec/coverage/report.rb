# frozen_string_literal: true

require 'simplecov'

repository_root = File.expand_path('../..', __dir__)
coverage_root = File.join(repository_root, 'coverage')
part_files = Dir[File.join(coverage_root, 'parts', '*.json')]

unless part_files.empty?
  SimpleCov.collate(part_files) do
    root repository_root
    coverage_dir 'coverage'
    cover 'plugins/**/*.rb', 'plugins/**/*.sh'
  end
end

node_coverage_dir = File.join(coverage_root, 'node-v8')
if Dir.exist?(node_coverage_dir) && !Dir.empty?(node_coverage_dir)
  system('npx', '--yes', 'c8@12', 'report',
         '--temp-directory', 'coverage/node-v8', '--reports-dir', 'coverage/node',
         '--reporter', 'text', '--reporter', 'html', '--include', 'plugins/**',
         chdir: repository_root, exception: true)
end
