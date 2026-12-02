# frozen_string_literal: true

RSpec.shared_context 'with the ESLint hook' do
  include_context 'with a temporary git project'

  let(:script_file) { write_file(File.join(project_dir, 'src', 'app.ts'), "export const answer = 42;\n") }

  def stub_eslint(output, exit_status)
    write_executable(File.join(project_dir, 'node_modules', '.bin', 'eslint'),
                     "#!/bin/sh\necho \"#{output} $*\"\nexit #{exit_status}\n")
  end

  def check(file_path, environment: {})
    run_hook(File.join(plugin_root('js-style'), 'scripts', 'eslint_check.mjs'),
             input: JSON.generate(tool_input: { file_path: file_path }), project_dir: project_dir,
             environment: environment)
  end
end
