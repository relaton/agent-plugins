# frozen_string_literal: true

RSpec.describe 'comment_check.mjs filter' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'ignores a file that is not JavaScript or TypeScript' do
    expect(write_new_content('notes.md', "// note\n").exit_status).to eq(0)
  end

  it 'ignores input without a file path' do
    expect(run_comment_check('Write', content: "// note\n").exit_status).to eq(0)
  end

  it 'ignores a file that does not exist' do
    expect(run_comment_check('Write', file_path: project_file('missing.ts'), content: "// note\n").exit_status).to eq(0)
  end

  it 'ignores a file outside the project' do
    path = write_file(File.join(workspace, 'scratchpad', 'repro.ts'), "// note\n")

    expect(run_comment_check('Write', file_path: path, content: "// note\n").exit_status).to eq(0)
  end
end

RSpec.describe 'comment_check.mjs Edit' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'reports a line comment that an edit adds' do
    report = edit_file('src/app.ts', "// explain the answer\nexport const answer = 42;\n",
                       old_string: 'export const answer', new_string: "// explain the answer\nexport const answer")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{src/app\.ts:1: // explain the answer})
  end

  it 'names the rule and the fix in the report' do
    report = write_new_content('src/app.ts', "// explain\nexport const answer = 42;\n")

    expect(report.stderr).to match(/Do not add comments/).and match(/Delete the comment/)
  end

  it 'ignores a comment that the edit does not change' do
    report = edit_file('src/app.ts', "// old comment\nexport const answer = 43;\n",
                       old_string: "// old comment\nexport const answer = 42;",
                       new_string: "// old comment\nexport const answer = 43;")

    expect(report.exit_status).to eq(0)
  end

  it 'ignores a comment in the file that is not on an added line' do
    report = edit_file('src/app.ts', "// old comment\nexport const answer = 43;\n",
                       old_string: '42', new_string: 'export const answer = 43;')

    expect(report.exit_status).to eq(0)
  end
end

RSpec.describe 'comment_check.mjs Write and MultiEdit' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'ignores a comment that a Write of a tracked file keeps' do
    commit_file(project_dir, 'src/app.ts', "// old comment\nexport const answer = 42;\n")

    expect(write_new_content('src/app.ts', "// old comment\nexport const answer = 43;\n").exit_status).to eq(0)
  end

  it 'reports a comment that a Write of a tracked file adds' do
    commit_file(project_dir, 'src/app.ts', "export const answer = 42;\n")

    report = write_new_content('src/app.ts', "// new comment\nexport const answer = 42;\n")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{:1: // new comment})
  end

  it 'reports the comments of all items of a MultiEdit' do
    report = multi_edit_file('src/app.ts', "// first\nexport const a = 1;\n// second\nexport const b = 2;\n",
                             [{ old_string: 'x', new_string: "// first\nexport const a = 1;" },
                              { old_string: 'y', new_string: "// second\nexport const b = 2;" }])

    expect(report).to have_attributes(exit_status: 2, stderr: %r{:1: // first})
    expect(report.stderr).to match(%r{:3: // second})
  end
end

RSpec.describe 'comment_check.mjs comment syntax' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'reports a trailing comment after code' do
    report = write_new_content('src/app.ts', "export const answer = 42; // the answer\n")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{src/app\.ts:1: // the answer})
  end

  it 'reports a block comment' do
    report = write_new_content('src/app.ts', "/* the answer */\nexport const answer = 42;\n")

    expect(report).to have_attributes(exit_status: 2, stderr: %r{:1: /\* the answer \*/})
  end

  it 'reports a JSDoc block before a function that is not exported' do
    report = write_new_content('src/app.ts', "/** Doubles. */\nfunction double(value) { return value * 2; }\n")

    expect(report.exit_status).to eq(2)
  end

  it 'ignores comment markers in strings and template literals' do
    content = "export const url = 'https://example.com';\n" \
              "export const path = \"a // b /* c */\";\n" \
              "export const text = `x // ${url} /* y */`;\n"

    expect(write_new_content('src/app.ts', content)).to have_attributes(exit_status: 0, stderr: '')
  end

  it 'ignores an escaped quote in a string' do
    expect(write_new_content('src/app.ts', "export const text = 'it\\'s // fine';\n").exit_status).to eq(0)
  end
end

RSpec.describe 'comment_check.mjs allowed exceptions' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  {
    'an ESLint directive with a rule and a reason' =>
      "// eslint-disable-next-line no-console -- the CLI prints\nconsole.log(1);\n",
    'a TypeScript error expectation with a reason' =>
      "// @ts-expect-error the type is wrong upstream\nexport const answer: string = 42;\n",
    'a Prettier directive' => "// prettier-ignore\nexport const grid = [1,0,\n  0,1];\n",
    'a triple-slash reference' => "/// <reference types=\"node\" />\nexport const answer = 42;\n",
    'a JSDoc block before an export' =>
      "/**\n * Doubles a value.\n */\nexport function double(value) { return value * 2; }\n",
    'a license header' =>
      "/*\n * Copyright 2026 Ribose\n * SPDX-License-Identifier: MIT\n */\nexport const answer = 42;\n"
  }.each do |description, content|
    it "allows #{description}" do
      expect(write_new_content('src/app.ts', content)).to have_attributes(exit_status: 0, stderr: '')
    end
  end
end

RSpec.describe 'comment_check.mjs malformed exceptions' do
  include_context 'with the comment hook', 'js-style', 'comment_check.mjs'

  it 'reports an ESLint directive without a reason' do
    expect(write_new_content('src/app.ts', "// eslint-disable-next-line no-console\nconsole.log(1);\n").exit_status)
      .to eq(2)
  end

  it 'reports a TypeScript ignore directive' do
    expect(write_new_content('src/app.ts', "// @ts-ignore\nexport const answer: string = 42;\n").exit_status).to eq(2)
  end

  it 'reports a license-like block after the first code line' do
    expect(write_new_content('src/app.ts', "export const answer = 42;\n/* Copyright note */\n").exit_status).to eq(2)
  end
end
