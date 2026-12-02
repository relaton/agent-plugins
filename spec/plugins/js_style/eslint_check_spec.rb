# frozen_string_literal: true

RSpec.describe 'eslint_check.mjs file filter' do
  include_context 'with the ESLint hook'

  it 'ignores a file that is not JavaScript or TypeScript' do
    stub_eslint('unexpected', 2)

    expect(check(write_file(File.join(project_dir, 'notes.md'), "# Notes\n")).exit_status).to eq(0)
  end

  it 'ignores input without a file path' do
    stub_eslint('unexpected', 2)

    expect(check(nil).exit_status).to eq(0)
  end

  it 'ignores a JavaScript file that does not exist' do
    stub_eslint('unexpected', 2)

    expect(check(File.join(project_dir, 'missing.js')).exit_status).to eq(0)
  end

  it 'ignores the file when the project has no local ESLint' do
    expect(check(script_file)).to have_attributes(exit_status: 0, stderr: '')
  end
end

RSpec.describe 'eslint_check.mjs result' do
  include_context 'with the ESLint hook'

  it 'passes a file without errors' do
    stub_eslint('', 0)

    expect(check(script_file)).to have_attributes(exit_status: 0, stderr: '')
  end

  it 'blocks the agent with the ESLint errors' do
    stub_eslint('1 problem', 1)

    expect(check(script_file)).to have_attributes(exit_status: 2, stderr: "1 problem --format stylish #{script_file}\n")
  end

  it 'reports an ESLint failure without blocking the agent' do
    stub_eslint('Oops! Something went wrong!', 2)

    expect(check(script_file)).to have_attributes(exit_status: 1, stderr: /\Aeslint could not run:\nOops!/)
  end
end
