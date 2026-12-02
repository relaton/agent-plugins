# frozen_string_literal: true

RSpec.describe 'review_turn.sh commits from a Bash call' do
  include_context 'with the turn review hook'

  before { review_turn('start-turn') }

  it 'writes the commit messages without a diff' do
    commit_file(project_dir, 'lib/invoice.rb', "class Invoice; end\n", message: 'Add the invoice model')
    record_bash_call

    expect(review).to include("## Commit messages\n", 'Add the invoice model')
    expect(review).not_to include('## Diff')
  end

  it 'writes no review when the turn has no commit and no changed file' do
    record_bash_call

    expect(review).to be_nil
  end
end

RSpec.describe 'review_turn.sh kinds of commits' do
  include_context 'with the turn review hook'

  before { review_turn('start-turn') }

  it 'writes the message of a cherry-picked commit' do
    git(project_dir, 'switch', '--quiet', '--create', 'side')
    commit_file(project_dir, 'side.txt', "Side\n", message: 'Change on the side branch')
    git(project_dir, 'switch', '--quiet', 'main')
    commit_file(project_dir, 'main.txt', "Main\n", message: 'Change on the main branch')
    review_turn('start-turn')
    git(project_dir, 'cherry-pick', 'side')
    record_bash_call

    expect(review).to include('Change on the side branch')
  end

  it 'writes the message of a revert commit' do
    git(project_dir, 'revert', '--no-edit', 'HEAD')
    record_bash_call

    expect(review).to include('Revert "Initial commit"')
  end
end

RSpec.describe 'review_turn.sh limits' do
  include_context 'with the turn review hook'

  it 'cuts the review at 200000 bytes' do
    review_turn('start-turn')
    record(write_file(File.join(project_dir, 'large.txt'), "#{'x' * 99}\n" * 3000))

    expect(File.size(review_file)).to eq(200_000)
  end

  it 'does nothing when jq is not installed' do
    bash_only_dir = FileUtils.mkdir_p(File.join(workspace, 'bash-only')).first
    File.symlink(executable_on_path('bash'), File.join(bash_only_dir, 'bash'))

    hook_run = run_hook([File.join(plugin_root('code-style'), 'scripts', 'review_turn.sh'), 'start-turn'],
                        input: '{"session_id":"session-1"}', project_dir: project_dir,
                        environment: { 'PATH' => bash_only_dir })

    expect(hook_run).to have_attributes(exit_status: 0, stderr: '')
    expect(File.exist?(File.join(session_dir, 'turn-start-commit'))).to be(false)
  end

  it 'does nothing in a directory that is not a git repository' do
    plain_dir = FileUtils.mkdir_p(File.join(workspace, 'plain')).first

    hook_run = review_turn('start-turn', directory: plain_dir)

    expect(hook_run).to have_attributes(exit_status: 0, stderr: '')
    expect(Dir.children(plain_dir)).to be_empty
  end
end
