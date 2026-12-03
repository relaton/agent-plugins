# frozen_string_literal: true

RSpec.shared_context 'with the comment hook' do |plugin_name, script_name|
  include_context 'with a temporary git project'

  def project_file(relative_path)
    File.join(project_dir, relative_path)
  end

  def edit_file(relative_path, content, old_string:, new_string:)
    path = write_file(project_file(relative_path), content)
    run_comment_check('Edit', file_path: path, old_string: old_string, new_string: new_string)
  end

  def write_new_content(relative_path, content)
    path = write_file(project_file(relative_path), content)
    run_comment_check('Write', file_path: path, content: content)
  end

  def multi_edit_file(relative_path, content, edits)
    path = write_file(project_file(relative_path), content)
    run_comment_check('MultiEdit', file_path: path, edits: edits)
  end

  define_method(:run_comment_check) do |tool_name, tool_input|
    run_hook(File.join(plugin_root(plugin_name), 'scripts', script_name),
             input: JSON.generate(tool_name: tool_name, tool_input: tool_input), project_dir: project_dir)
  end
end
