#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'
require 'ripper'

Encoding.default_external = Encoding::UTF_8

RUBY_FILE = %r{\.(rb|rake|gemspec)\z|(\A|/)(Gemfile|Rakefile)\z}
COMMENT_TOKENS = %i[on_comment on_embdoc_beg].freeze
NON_CODE_TOKENS = %i[on_comment on_embdoc_beg on_embdoc on_embdoc_end on_sp on_nl on_ignored_nl].freeze
MAGIC_COMMENT = /\A#\s*(-\*-.*)?(frozen_string_literal|encoding|coding|warn_indent|shareable_constant_value)\s*:/i
ALLOWED_DIRECTIVES = [
  /\A#\s*rubocop:(disable|todo)\s+\S.*\s--\s+\S/,
  /\A#\s*rubocop:enable\s+\S/,
  /\A#\s*:nodoc:\s*\z/
].freeze
YARD_TAG = /\A\s*#\s*@\w+/
DOCUMENTED_DEFINITION = /\A\s*(def|class|module|attr_\w+)\b|\A\s*[A-Z]\w*\s*=/
GEM_LIBRARY_FOLDER = 'lib/'
FIX_INSTRUCTIONS = <<~TEXT
  Rule: Do not add comments. Express intent through names and small functions.
  Delete the comment. The allowed exceptions are:
  - A shebang and magic comments before the first code line.
  - YARD docs with tags on the public API of a gem, in `lib/`.
  - `# rubocop:disable <Cop> -- <reason>` and `# rubocop:enable <Cop>`.
  - `# :nodoc:`.
TEXT

Comment = Struct.new(:line, :text)

def inside_project?(file, project)
  File.realpath(file).start_with?(File.join(File.realpath(project), ''))
rescue SystemCallError
  false
end

def committed_content(file)
  content, _errors, status = Open3.capture3('git', 'show', "HEAD:./#{File.basename(file)}",
                                            chdir: File.dirname(file))
  status.success? ? content : ''
rescue SystemCallError
  ''
end

def text_changes(hook_input, file)
  tool_input = hook_input['tool_input']
  return [[committed_content(file), tool_input['content'].to_s]] if hook_input['tool_name'] == 'Write'

  edits = tool_input['edits'].is_a?(Array) ? tool_input['edits'] : [tool_input]
  edits.grep(Hash).map { |edit| [edit['old_string'].to_s, edit['new_string'].to_s] }
end

def scrubbed(text)
  text.dup.force_encoding(Encoding::UTF_8).scrub
end

def first_code_line(tokens)
  code_token = tokens.find { |(_position, type, _text)| !NON_CODE_TOKENS.include?(type) }
  code_token ? code_token.first.first : Float::INFINITY
end

def comments(tokens)
  tokens.select { |(_position, type, _text)| COMMENT_TOKENS.include?(type) }
        .map { |((line, _column), _type, text)| Comment.new(line, text.chomp.rstrip) }
end

def comment_line?(source_line)
  source_line.to_s.lstrip.start_with?('#')
end

def comment_block(source_lines, line)
  block_start = line
  block_start -= 1 while block_start > 1 && comment_line?(source_lines[block_start - 2])
  block_end = line
  block_end += 1 while block_end < source_lines.size && comment_line?(source_lines[block_end])
  [block_start, block_end]
end

def yard_documentation?(comment, source_lines)
  return false unless comment_line?(source_lines[comment.line - 1])

  block_start, block_end = comment_block(source_lines, comment.line)
  source_lines[(block_start - 1)...block_end].any?(YARD_TAG) &&
    source_lines[block_end].to_s.match?(DOCUMENTED_DEFINITION)
end

def header_comment?(comment, code_line)
  return false unless comment.line < code_line

  (comment.line == 1 && comment.text.start_with?('#!')) || comment.text.match?(MAGIC_COMMENT)
end

def allowed?(comment, source_lines, code_line, gem_library_file)
  header_comment?(comment, code_line) || ALLOWED_DIRECTIVES.any? { |directive| comment.text.match?(directive) } ||
    (gem_library_file && yard_documentation?(comment, source_lines))
end

def added?(comment, changes)
  changes.any? { |before, after| after.include?(comment.text) && !before.include?(comment.text) }
end

hook_input = JSON.parse($stdin.read)
hook_input['tool_input'] = {} unless hook_input['tool_input'].is_a?(Hash)
file = hook_input['tool_input']['file_path'].to_s
exit 0 unless file.match?(RUBY_FILE) && File.file?(file)

project = ENV.fetch('CLAUDE_PROJECT_DIR', Dir.pwd)
exit 0 unless inside_project?(file, project)

reported_path = File.realpath(file).delete_prefix(File.join(File.realpath(project), ''))
source = scrubbed(File.read(file))
source_lines = source.lines.map(&:chomp)
tokens = Ripper.lex(source)
code_line = first_code_line(tokens)
changes = text_changes(hook_input, file).map { |before, after| [scrubbed(before), scrubbed(after)] }
gem_library_file = reported_path.start_with?(GEM_LIBRARY_FOLDER)

added_comments = comments(tokens).select do |comment|
  added?(comment, changes) && !allowed?(comment, source_lines, code_line, gem_library_file)
end
exit 0 if added_comments.empty?

findings = added_comments.map { |comment| "#{reported_path}:#{comment.line}: #{comment.text}" }
warn "The edit adds comments that the rules do not allow:\n#{findings.join("\n")}\n#{FIX_INSTRUCTIONS}"
exit 2
