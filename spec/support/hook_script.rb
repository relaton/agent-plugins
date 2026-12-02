# frozen_string_literal: true

module HookScript
  REPOSITORY_ROOT = File.expand_path('../..', __dir__)

  GIT_ENVIRONMENT = {
    'GIT_CONFIG_GLOBAL' => File::NULL,
    'GIT_CONFIG_NOSYSTEM' => '1',
    'GIT_AUTHOR_NAME' => 'Spec Author',
    'GIT_AUTHOR_EMAIL' => 'author@example.com',
    'GIT_COMMITTER_NAME' => 'Spec Author',
    'GIT_COMMITTER_EMAIL' => 'author@example.com',
    'GIT_DIR' => nil,
    'GIT_WORK_TREE' => nil,
    'GIT_INDEX_FILE' => nil,
    'GIT_OBJECT_DIRECTORY' => nil
  }.freeze

  HookRun = Struct.new(:stdout, :stderr, :exit_status)

  def plugin_root(plugin_name)
    File.join(REPOSITORY_ROOT, 'plugins', plugin_name)
  end

  def run_hook(command, input:, project_dir:, plugin: nil, environment: {})
    command = Array(command)
    command, environment = HookCoverage.instrument(command, environment) if HookCoverage.enabled?
    stdout, stderr, status = without_bundler do
      hook_environment = claude_environment(project_dir, plugin).merge(environment)
      Open3.capture3(hook_environment, *command, stdin_data: input, chdir: project_dir)
    end
    HookRun.new(stdout, stderr, status.exitstatus)
  end

  def git(project_dir, *arguments)
    stdout, stderr, status = Open3.capture3(GIT_ENVIRONMENT, 'git', '-C', project_dir, *arguments)
    raise "git #{arguments.join(' ')} failed: #{stderr}" unless status.success?

    stdout
  end

  def create_git_repository(directory)
    FileUtils.mkdir_p(directory)
    git(directory, 'init', '--quiet', '--initial-branch=main')
    directory
  end

  def commit_file(project_dir, relative_path, content, message: "Add #{relative_path}")
    write_file(File.join(project_dir, relative_path), content)
    git(project_dir, 'add', relative_path)
    git(project_dir, 'commit', '--quiet', '--message', message)
    git(project_dir, 'rev-parse', 'HEAD').strip
  end

  def write_file(path, content)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
    path
  end

  def write_executable(path, script)
    write_file(path, script)
    File.chmod(0o755, path)
    path
  end

  def path_with(directory)
    host_path = defined?(Bundler) ? Bundler.original_env.fetch('PATH') : ENV.fetch('PATH')
    [directory, host_path].join(File::PATH_SEPARATOR)
  end

  def executable_on_path(name)
    ENV.fetch('PATH').split(File::PATH_SEPARATOR).map { |directory| File.join(directory, name) }
       .find { |path| File.file?(path) && File.executable?(path) }
  end

  private

  def claude_environment(project_dir, plugin)
    inherited_claude_variables = ENV.keys.grep(/\ACLAUDE_/).to_h { |name| [name, nil] }
    inherited_claude_variables.merge(GIT_ENVIRONMENT).merge(
      'CLAUDE_PROJECT_DIR' => project_dir,
      'CLAUDE_PLUGIN_ROOT' => plugin && plugin_root(plugin)
    )
  end

  def without_bundler(&)
    defined?(Bundler) ? Bundler.with_unbundled_env(&) : yield
  end
end
