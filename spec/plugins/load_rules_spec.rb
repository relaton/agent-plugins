# frozen_string_literal: true

{
  'code-style' => %w[comments.md naming.md writing-style.md],
  'js-style' => %w[javascript.md],
  'ruby-style' => %w[ruby.md]
}.each do |plugin_name, rule_files|
  RSpec.describe "load_rules.sh of #{plugin_name}" do
    include_context 'with a temporary git project'

    let(:rules_text) do
      rule_files.map { |rule_file| File.read(File.join(plugin_root(plugin_name), 'rules', rule_file)) }.join
    end
    let(:session_rules_dir) { File.join(project_dir, '.git', 'code-style', 'session-1', 'rules') }

    def load_rules(plugin_name, input)
      run_hook(File.join(plugin_root(plugin_name), 'scripts', 'load_rules.sh'),
               input: input, project_dir: project_dir, plugin: plugin_name)
    end

    it 'prints the rule files' do
      expect(load_rules(plugin_name, '{"session_id":"session-1"}'))
        .to have_attributes(exit_status: 0, stdout: rules_text)
    end

    it 'copies the rule files to the session directory with the plugin name as prefix' do
      load_rules(plugin_name, '{"session_id":"session-1"}')

      expect(Dir.children(session_rules_dir))
        .to match_array(rule_files.map { |rule_file| "#{plugin_name}-#{rule_file}" })
    end

    it 'only prints the rules when the input has no session id' do
      expect(load_rules(plugin_name, '{}').stdout).to eq(rules_text)
      expect(File.exist?(File.join(project_dir, '.git', 'code-style'))).to be(false)
    end
  end
end

RSpec.describe 'load_rules.sh outside a git repository' do
  include_context 'with a temporary git project'

  %w[code-style js-style ruby-style].each do |plugin_name|
    it "prints the rules of #{plugin_name} and copies nothing" do
      plain_dir = FileUtils.mkdir_p(File.join(workspace, 'plain')).first

      hook_run = run_hook(File.join(plugin_root(plugin_name), 'scripts', 'load_rules.sh'),
                          input: '{"session_id":"session-1"}', project_dir: plain_dir, plugin: plugin_name)

      expect(hook_run).to have_attributes(exit_status: 0, stdout: start_with('# '))
      expect(Dir.children(plain_dir)).to be_empty
    end
  end
end
