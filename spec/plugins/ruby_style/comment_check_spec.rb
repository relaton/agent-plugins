# frozen_string_literal: true

RSpec.describe 'comment_check.rb filter' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'ignores a file that is not Ruby' do
    expect(write_new_content('notes.md', "# Notes\n").exit_status).to eq(0)
  end

  it 'ignores input without a file path' do
    expect(run_comment_check('Write', content: "# note\n").exit_status).to eq(0)
  end

  it 'ignores a file that does not exist' do
    expect(run_comment_check('Write', file_path: project_file('missing.rb'), content: "# note\n").exit_status).to eq(0)
  end

  it 'ignores a file outside the project' do
    path = write_file(File.join(workspace, 'scratchpad', 'repro.rb'), "# note\n")

    expect(run_comment_check('Write', file_path: path, content: "# note\n").exit_status).to eq(0)
  end

  it 'checks a Gemfile' do
    expect(write_new_content('Gemfile', "# gems\nsource 'https://rubygems.org'\n").exit_status).to eq(2)
  end
end

RSpec.describe 'comment_check.rb Edit' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'reports a comment that an edit adds' do
    report = edit_file('lib/answer.rb', "# explain the answer\nANSWER = 42\n",
                       old_string: 'ANSWER', new_string: "# explain the answer\nANSWER")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{lib/answer\.rb:1: # explain the answer})
  end

  it 'names the rule and the fix in the report' do
    report = write_new_content('lib/answer.rb', "# explain\nANSWER = 42\n")

    expect(report.stderr).to match(/Do not add comments/).and match(/Delete the comment/)
  end

  it 'ignores a comment that the edit does not change' do
    report = edit_file('lib/answer.rb', "# old comment\nANSWER = 43\n",
                       old_string: "# old comment\nANSWER = 42", new_string: "# old comment\nANSWER = 43")

    expect(report.exit_status).to eq(0)
  end

  it 'reports the comments of all items of a MultiEdit' do
    report = multi_edit_file('lib/answer.rb', "# first\nA = 1\n# second\nB = 2\n",
                             [{ old_string: 'x', new_string: "# first\nA = 1" },
                              { old_string: 'y', new_string: "# second\nB = 2" }])

    expect(report).to have_attributes(exit_status: 2, stderr: /:1: # first/)
    expect(report.stderr).to match(/:3: # second/)
  end
end

RSpec.describe 'comment_check.rb Write' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'ignores a comment that a Write of a tracked file keeps' do
    commit_file(project_dir, 'lib/answer.rb', "# old comment\nANSWER = 42\n")

    expect(write_new_content('lib/answer.rb', "# old comment\nANSWER = 43\n").exit_status).to eq(0)
  end

  it 'reports a comment that a Write of a tracked file adds' do
    commit_file(project_dir, 'lib/answer.rb', "ANSWER = 42\n")

    expect(write_new_content('lib/answer.rb', "# new comment\nANSWER = 42\n"))
      .to have_attributes(exit_status: 2, stderr: /:1: # new comment/)
  end
end

RSpec.describe 'comment_check.rb comment syntax' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'reports a trailing comment after code' do
    expect(write_new_content('lib/answer.rb', "ANSWER = 42 # the answer\n"))
      .to have_attributes(exit_status: 2, stderr: /:1: # the answer/)
  end

  it 'reports an embedded document' do
    expect(write_new_content('lib/answer.rb', "=begin\nthe answer\n=end\nANSWER = 42\n"))
      .to have_attributes(exit_status: 2, stderr: /:1: =begin/)
  end

  it 'ignores a hash sign in a string and in an interpolation' do
    content = "NAME = 'a # b'\nTEXT = \"x #\{NAME} # y\"\n"

    expect(write_new_content('lib/answer.rb', content)).to have_attributes(exit_status: 0, stderr: '')
  end

  it 'reports a comment block without YARD tags before a method' do
    expect(write_new_content('lib/answer.rb', "# Returns the answer.\ndef answer = 42\n").exit_status).to eq(2)
  end
end

RSpec.describe 'comment_check.rb allowed exceptions' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  {
    'a shebang' => "#!/usr/bin/env ruby\nputs 42\n",
    'magic comments' => "# frozen_string_literal: true\n# encoding: utf-8\n\nANSWER = 42\n",
    'a RuboCop directive with a reason' =>
      "def answer # rubocop:disable Naming/PredicateMethod -- public API\n  42\nend\n",
    'a RuboCop enable directive' => "ANSWER = 42\n# rubocop:enable Style/Documentation\n",
    'a nodoc marker' => "class Answer # :nodoc:\nend\n",
    'a YARD block before a method' => "# Returns the answer.\n# @return [Integer]\ndef answer = 42\n",
    'a YARD block before a class' => "# @api public\nclass Answer\nend\n"
  }.each do |description, content|
    it "allows #{description}" do
      expect(write_new_content('lib/answer.rb', content)).to have_attributes(exit_status: 0, stderr: '')
    end
  end
end

RSpec.describe 'comment_check.rb malformed exceptions' do
  include_context 'with the comment hook', 'ruby-style', 'comment_check.rb'

  it 'reports a RuboCop disable directive without a reason' do
    expect(write_new_content('lib/answer.rb', "ANSWER = 42 # rubocop:disable Style/Foo\n").exit_status).to eq(2)
  end

  it 'reports a magic comment after the first code line' do
    expect(write_new_content('lib/answer.rb', "ANSWER = 42\n# frozen_string_literal: true\n").exit_status).to eq(2)
  end

  it 'reports a YARD block that is not before a definition' do
    expect(write_new_content('lib/answer.rb', "# @return [Integer]\n\nputs 42\n").exit_status).to eq(2)
  end
end
