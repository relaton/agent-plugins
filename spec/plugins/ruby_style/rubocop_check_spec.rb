# frozen_string_literal: true

RSpec.describe 'rubocop_check.rb file filter' do
  include_context 'with the RuboCop hook'

  before { stub_rubocop(exit_status: 3) }

  it 'ignores a file that is not Ruby' do
    expect(check(write_file(File.join(project_dir, 'notes.md'), "# Notes\n")).exit_status).to eq(0)
  end

  it 'ignores a Ruby file that does not exist' do
    expect(check(File.join(project_dir, 'missing.rb')).exit_status).to eq(0)
  end

  it 'sends a Gemfile to RuboCop' do
    write_executable(File.join(stub_bin_dir, 'rubocop'), "#!/bin/sh\necho \"$*\" > '#{workspace}/command'\n")
    gemfile = write_file(File.join(project_dir, 'Gemfile'), "source 'https://rubygems.org'\n")
    check(gemfile)

    expect(File.read(File.join(workspace, 'command'))).to include(gemfile)
  end
end

RSpec.describe 'rubocop_check.rb project boundary' do
  include_context 'with the RuboCop hook'

  before { stub_rubocop(exit_status: 3) }

  it 'ignores a Ruby file outside the project' do
    expect(check(write_file(File.join(workspace, 'scratchpad', 'repro.rb'), "puts 'hi'\n")).exit_status).to eq(0)
  end

  it 'ignores a Ruby file in a folder whose name starts with the project name' do
    expect(check(write_file("#{project_dir}-copy/app.rb", "puts 'hi'\n")).exit_status).to eq(0)
  end

  it 'checks a Ruby file that the agent reaches through a symbolic link to the project' do
    write_file(File.join(project_dir, 'app.rb'), "puts 'hi'\n")
    File.symlink(project_dir, File.join(workspace, 'linked-project'))

    expect(check(File.join(workspace, 'linked-project', 'app.rb')).exit_status).to eq(1)
  end

  it 'ignores the file when the project folder does not exist' do
    ruby_file = write_file(File.join(project_dir, 'app.rb'), "puts 'hi'\n")

    expect(check(ruby_file, environment: { 'CLAUDE_PROJECT_DIR' => File.join(workspace, 'missing') }))
      .to have_attributes(exit_status: 0, stderr: '')
  end
end

RSpec.describe 'rubocop_check.rb report' do
  include_context 'with the RuboCop hook'

  let(:ruby_file) { write_file(File.join(project_dir, 'lib', 'café.rb'), "puts 'hello'\n") }
  let(:offense_report) do
    { files: [{ path: 'lib/café.rb',
                offenses: [{ severity: 'convention', cop_name: 'Style/Example', message: 'Use “quotes”.',
                             location: { line: 1, column: 6 } }] }] }
  end

  it 'passes a clean Ruby file' do
    stub_rubocop(stdout: JSON.generate(files: [{ path: 'lib/café.rb', offenses: [] }]))

    expect(check(ruby_file)).to have_attributes(exit_status: 0, stderr: '')
  end

  it 'blocks the agent with one line for each offense' do
    stub_rubocop(stdout: JSON.generate(offense_report), exit_status: 1)

    expect(check(ruby_file)).to have_attributes(
      exit_status: 2, stderr: "lib/café.rb:1:6: convention: Style/Example: Use “quotes”.\n"
    )
  end

  it 'reads non-ASCII input and output as UTF-8 when the locale is C' do
    stub_rubocop(stdout: JSON.generate(offense_report), exit_status: 1)

    hook_run = check(ruby_file, environment: { 'LANG' => 'C', 'LC_ALL' => 'C' })

    expect(hook_run).to have_attributes(exit_status: 2, stderr: include('Use “quotes”.'))
  end
end

RSpec.describe 'rubocop_check.rb when RuboCop cannot run' do
  include_context 'with the RuboCop hook'

  let(:ruby_file) { write_file(File.join(project_dir, 'app.rb'), "puts 'hello'\n") }

  it 'reports the failure without blocking the agent' do
    stub_failing_command('rubocop', 'cannot load such file -- rubocop-rails', 2)

    expect(check(ruby_file)).to have_attributes(exit_status: 1, stderr: /rubocop could not run:\n.*rubocop-rails/)
  end

  it 'reports a broken bundle without blocking the agent' do
    write_file(File.join(project_dir, 'Gemfile.lock'), "GEM\n  specs:\n    rubocop (1.80.0)\n")
    stub_failing_command('bundle', 'Could not find rubocop-1.80.0 in locally installed gems', 7)

    expect(check(ruby_file)).to have_attributes(exit_status: 1, stderr: /rubocop could not run:\n.*Could not find/)
  end
end

RSpec.describe 'rubocop_check.rb command choice' do
  include_context 'with the RuboCop hook'

  let(:ruby_file) { write_file(File.join(project_dir, 'app.rb'), "puts 'hello'\n") }

  def recorded_command
    check(ruby_file)
    File.read(File.join(workspace, 'command'))
  end

  before do
    %w[rubocop bundle].each do |name|
      write_executable(File.join(stub_bin_dir, name),
                       "#!/bin/sh\necho \"#{name} $*\" > '#{workspace}/command'\necho '{\"files\":[]}'\n")
    end
  end

  it 'runs the bundled RuboCop when Gemfile.lock lists it' do
    write_file(File.join(project_dir, 'Gemfile.lock'), "GEM\n  specs:\n    rubocop (1.80.0)\n")

    expect(recorded_command).to eq("bundle exec rubocop --format json --force-exclusion #{ruby_file}\n")
  end

  it 'runs the RuboCop on PATH when the bundle does not include it' do
    expect(recorded_command).to eq("rubocop --format json --force-exclusion #{ruby_file}\n")
  end
end

RSpec.describe 'rubocop_check.rb unexpected RuboCop output' do
  include_context 'with the RuboCop hook'

  let(:ruby_file) { write_file(File.join(project_dir, 'app.rb'), "puts 'hello'\n") }

  it 'reports JSON that is not a RuboCop report' do
    stub_rubocop(stdout: '{"files":{}}', exit_status: 0)

    expect(check(ruby_file)).to have_attributes(exit_status: 1, stderr: start_with("rubocop could not run:\n"))
  end

  it 'reports a valid report with an unexpected exit status' do
    stub_rubocop(stdout: '{"files":[]}', exit_status: 2)

    expect(check(ruby_file)).to have_attributes(exit_status: 1, stderr: start_with("rubocop could not run:\n"))
  end

  it 'shows only the first 5 lines of the failure output' do
    stub_failing_command('rubocop', (1..8).map { |number| "line #{number}" }.join("\n"), 2)

    expect(check(ruby_file).stderr).to eq("rubocop could not run:\n#{(1..5).map { |number| "line #{number}\n" }.join}")
  end
end
