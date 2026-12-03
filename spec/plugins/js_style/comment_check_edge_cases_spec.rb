# frozen_string_literal: true

RSpec.describe 'comment_check.mjs edge cases' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'finds a comment after a nested template literal' do
    content = "export const text = `a ${`b`} c`;\n// after the template\n"

    expect(write_new_content('src/app.ts', content)).to have_attributes(exit_status: 2, stderr: %r{:2: // after})
  end

  it 'allows a line-comment license header' do
    content = "// SPDX-License-Identifier: MIT\nexport const answer = 42;\n"

    expect(write_new_content('src/app.ts', content)).to have_attributes(exit_status: 0, stderr: '')
  end

  it 'allows a JSDoc block before a CommonJS export' do
    expect(write_new_content('src/app.js', "/** Doubles. */\nmodule.exports = (value) => value * 2;\n").exit_status)
      .to eq(0)
  end

  it 'reports a block comment when the edit changes only a later line of it' do
    report = edit_file('src/app.ts', "/*\n * first\n * second line\n */\nexport const answer = 42;\n",
                       old_string: ' * first', new_string: " * first\n * second line")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{:1: /\*})
  end
end

RSpec.describe 'comment_check.mjs unusual input' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'ignores an item of a MultiEdit that is not an object' do
    expect(multi_edit_file('src/app.ts', "export const answer = 42;\n", [nil]).exit_status).to eq(0)
  end

  it 'ignores a folder with a script name' do
    FileUtils.mkdir_p(project_file('folder.ts'))

    expect(run_comment_check('Write', file_path: project_file('folder.ts'), content: '').exit_status).to eq(0)
  end
end
