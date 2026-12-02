# frozen_string_literal: true

RSpec.describe 'Plugin hook configuration' do
  hook_files = Dir[File.join(HookScript::REPOSITORY_ROOT, 'plugins', '*', 'hooks', 'hooks.json')].sort

  it 'finds a hooks.json file in each plugin' do
    plugin_directories = Dir[File.join(HookScript::REPOSITORY_ROOT, 'plugins', '*')]

    expect(hook_files.map { |path| File.dirname(path, 2) }).to match_array(plugin_directories)
  end

  hook_files.each do |hook_file|
    plugin_directory = File.dirname(hook_file, 2)

    describe File.basename(plugin_directory) do
      let(:command_hooks) do
        JSON.parse(File.read(hook_file)).fetch('hooks').values.flatten
            .flat_map { |matcher_group| matcher_group.fetch('hooks') }
            .select { |hook| hook['type'] == 'command' }
      end

      let(:script_paths) do
        command_hooks.map do |hook|
          hook.fetch('command').split.first.sub('${CLAUDE_PLUGIN_ROOT}', plugin_directory)
        end
      end

      it 'refers only to scripts that exist and are executable' do
        expect(script_paths).not_to be_empty
        expect(script_paths).to all(satisfy { |path| File.file?(path) && File.executable?(path) })
      end
    end
  end
end
