# frozen_string_literal: true

RSpec.shared_context 'with the RuboCop hook' do
  include_context 'with a temporary git project'

  def stub_rubocop(stdout: '', exit_status: 0)
    write_file(File.join(workspace, 'rubocop.stdout'), stdout)
    write_executable(File.join(stub_bin_dir, 'rubocop'), <<~SH)
      #!/bin/sh
      cat "#{workspace}/rubocop.stdout"
      exit #{exit_status}
    SH
  end

  def stub_failing_command(name, message, exit_status)
    write_executable(File.join(stub_bin_dir, name), "#!/bin/sh\necho '#{message}' >&2\nexit #{exit_status}\n")
  end

  def check(file_path, environment: {})
    run_hook(File.join(plugin_root('ruby-style'), 'scripts', 'rubocop_check.rb'),
             input: JSON.generate(tool_input: { file_path: file_path }),
             project_dir: project_dir,
             environment: { 'PATH' => path_with(stub_bin_dir) }.merge(environment))
  end
end
