# frozen_string_literal: true

RSpec.describe 'comment_check.rb edge cases' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'reports a YARD block outside the lib folder' do
    expect(write_new_content('app/answer.rb', "# @return [Integer]\ndef answer = 42\n").exit_status).to eq(2)
  end

  it 'ignores a hash sign in a heredoc' do
    expect(write_new_content('lib/answer.rb', "TEXT = <<~TEXT\n  # not a comment\nTEXT\n").exit_status).to eq(0)
  end

  it 'checks a file with invalid UTF-8' do
    report = edit_file('lib/answer.rb', "# note\nNAME = '\xFF'\n".b, old_string: 'NAME', new_string: "# note\nNAME")

    expect(report).to have_attributes(exit_status: 2, stderr: /:1: # note/)
  end
end

RSpec.describe 'comment_check.rb unusual input' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  let(:script) { File.join(plugin_root('ruby-style'), 'scripts', 'comment_check.rb') }

  it 'ignores input whose tool input is not an object' do
    expect(run_hook(script, input: '{"tool_input":null}', project_dir: project_dir).exit_status).to eq(0)
  end

  it 'ignores a folder with a Ruby file name' do
    FileUtils.mkdir_p(project_file('folder.rb'))

    expect(run_comment_check('Write', file_path: project_file('folder.rb'), content: '').exit_status).to eq(0)
  end

  it 'treats each comment of a Write as added when git is missing' do
    File.symlink(RbConfig.ruby, File.join(stub_bin_dir, 'ruby'))
    path = write_file(project_file('lib/answer.rb'), "# note\nANSWER = 42\n")

    hook_input = JSON.generate(tool_name: 'Write', tool_input: { file_path: path, content: '# note' })
    report = run_hook(script, input: hook_input, project_dir: project_dir, environment: { 'PATH' => stub_bin_dir })

    expect(report).to have_attributes(exit_status: 2, stderr: /:1: # note/)
  end
end
