# frozen_string_literal: true

RSpec.describe 'review_turn.sh session lifecycle' do
  include_context 'with the turn review hook'

  it 'stores the HEAD commit at the start of a turn' do
    review_turn('start-turn')

    expect(File.read(File.join(session_dir, 'turn-start-commit')).strip)
      .to eq(git(project_dir, 'rev-parse', 'HEAD').strip)
  end

  it 'removes the review of the previous turn at the start of a turn' do
    review_turn('start-turn')
    record(write_file(File.join(project_dir, 'README.md'), "New line\n"))
    review_turn('start-turn')

    expect(review).to be_nil
  end

  it 'removes the session directory at the end of the session' do
    review_turn('start-turn')
    review_turn('end-session')

    expect(File.exist?(session_dir)).to be(false)
  end

  it 'does nothing when the input has no session id' do
    expect(review_turn('start-turn', {}).exit_status).to eq(0)
    expect(File.exist?(File.join(session_dir, 'turn-start-commit'))).to be(false)
  end

  it 'rejects an unknown action' do
    expect(review_turn('stop')).to have_attributes(exit_status: 1, stderr: /Usage: review_turn.sh/)
  end
end

RSpec.describe 'review_turn.sh changed files' do
  include_context 'with the turn review hook'

  before { review_turn('start-turn') }

  it 'writes the rules and the diff of a changed tracked file' do
    record(write_file(File.join(project_dir, 'README.md'), "New line\n"))

    expect(review).to include("# Rules\n", "# Naming\nUse domain names.\n", "## Diff\n", "-Old line\n", "+New line\n")
  end

  it 'writes the diff of a new untracked file' do
    record(write_file(File.join(project_dir, 'lib', 'invoice.rb'), "class Invoice; end\n"))

    expect(review).to include('new file mode', "+class Invoice; end\n")
  end

  it 'ignores a file outside the repository' do
    record(write_file(File.join(project_dir, 'README.md'), "New line\n"))
    record(write_file(File.join(workspace, 'outside.txt'), "Outside\n"))

    expect(File.readlines(File.join(session_dir, 'changed-files'), chomp: true)).to eq(['README.md'])
    expect(review).not_to include('Outside')
  end

  it 'lists each changed file once' do
    readme = write_file(File.join(project_dir, 'README.md'), "New line\n")
    2.times { record(readme) }

    expect(File.readlines(File.join(session_dir, 'changed-files'), chomp: true)).to eq(['README.md'])
  end
end

RSpec.describe 'review_turn.sh commit messages' do
  include_context 'with the turn review hook'

  it 'writes the message of a commit made in the turn' do
    review_turn('start-turn')
    commit_file(project_dir, 'lib/invoice.rb', "class Invoice; end\n", message: 'Add the invoice model')
    record(File.join(project_dir, 'lib', 'invoice.rb'))

    expect(review).to include("## Commit messages\n", 'Add the invoice model')
  end

  it 'writes the message of the first commit of a new repository' do
    new_repository = create_git_repository(File.join(workspace, 'new-repository'))
    review_turn('start-turn', directory: new_repository)
    commit_file(new_repository, 'README.md', "Hello\n", message: 'Create the repository')
    record(File.join(new_repository, 'README.md'), directory: new_repository)

    expect(File.read(File.join(new_repository, '.git', 'code-style', 'session-1', 'review.md')))
      .to include('Create the repository')
  end
end

RSpec.describe 'review_turn.sh pulled commits' do
  include_context 'with the turn review hook'

  it 'ignores a commit that a pull brought into the turn' do
    upstream_dir = File.join(workspace, 'project')
    clone_dir = File.join(workspace, 'clone')
    git(workspace, 'clone', '--quiet', upstream_dir, clone_dir)
    review_turn('start-turn', directory: clone_dir)
    commit_file(upstream_dir, 'CHANGELOG.md', "Upstream\n", message: 'Change from another author')
    git(clone_dir, 'pull', '--quiet', '--ff-only')
    record(write_file(File.join(clone_dir, 'notes.md'), "Notes\n"), directory: clone_dir)

    clone_review = File.read(File.join(clone_dir, '.git', 'code-style', 'session-1', 'review.md'))
    expect(clone_review).to include('+Notes')
    expect(clone_review).not_to include('Change from another author')
  end
end
