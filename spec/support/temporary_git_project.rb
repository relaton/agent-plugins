# frozen_string_literal: true

RSpec.shared_context 'with a temporary git project' do
  let(:workspace) { File.realpath(Dir.mktmpdir('hook-spec')) }
  let(:project_dir) { create_git_repository(File.join(workspace, 'project')) }
  let(:stub_bin_dir) { FileUtils.mkdir_p(File.join(workspace, 'bin')).first }

  after { FileUtils.remove_entry(workspace) }
end
