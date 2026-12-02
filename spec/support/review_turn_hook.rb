# frozen_string_literal: true

RSpec.shared_context 'with the turn review hook' do
  include_context 'with a temporary git project'

  let(:session_dir) { File.join(project_dir, '.git', 'code-style', 'session-1') }
  let(:review_file) { File.join(session_dir, 'review.md') }

  before do
    commit_file(project_dir, 'README.md', "Old line\n", message: 'Initial commit')
    write_file(File.join(session_dir, 'rules', 'code-style-naming.md'), "# Naming\nUse domain names.\n")
  end

  def review_turn(action, input = { session_id: 'session-1' }, directory: project_dir)
    run_hook([File.join(plugin_root('code-style'), 'scripts', 'review_turn.sh'), action],
             input: JSON.generate(input), project_dir: directory)
  end

  def record(file_path, directory: project_dir)
    review_turn('record', { session_id: 'session-1', tool_input: { file_path: file_path } }, directory: directory)
  end

  def record_bash_call
    review_turn('record', { session_id: 'session-1', tool_input: { command: 'git commit' } })
  end

  def review
    File.exist?(review_file) ? File.read(review_file) : nil
  end
end
