# frozen_string_literal: true

require "digest"
require "tmpdir"

# A temp folder with a fake home, project and notes folder for the cleanup
# tests. HOME, the tool homes and NOTES_FOLDER point into it, so no test can
# reach real files.
module CleanupHelpers
  include CLIHelpers

  ENV_KEYS = %w[HOME CODEX_HOME CLAUDE_CONFIG_DIR NOTES_FOLDER].freeze

  def setup
    @root = File.realpath(Dir.mktmpdir)
    @home, @project, @notes = %w[home project notes].map { |name| File.join(@root, name) }
    [@home, @project].each { |dir| FileUtils.mkdir_p(dir) }
    @saved = ENV.to_h.slice(*ENV_KEYS)
    ENV.update("HOME" => @home, "NOTES_FOLDER" => @notes, "CODEX_HOME" => nil, "CLAUDE_CONFIG_DIR" => nil)
  end

  def teardown
    ENV_KEYS.each { |key| ENV[key] = @saved[key] }
    FileUtils.remove_entry(@root)
  end

  # Runs cleanup on the temp project; returns the exit code, stdout lines and stderr text.
  def cleanup(*options)
    code, out, err = run_cli("cleanup", @project, *options)
    [code, out.lines(chomp: true), err]
  end

  def write(path, text)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
    path
  end

  # An agent file as the gem wrote it: marked, and not edited since.
  def generated(path)
    toml = path.end_with?(".toml")
    content = toml ? "name = \"agent\"\n" : "---\nname: agent\n---\nRead the code.\n"
    write(path, MyRubyCodingAgents::Generated.stamp(content, style: toml ? :toml : :markdown))
  end

  # The hook script as older versions wrote it next to the Claude agents folder.
  def hook_script(root = File.join(@project, ".claude"))
    template = File.expand_path("../../templates/hooks/memory_check.rb", __dir__)
    write(File.join(root, "hooks/my-ruby-coding-agents/memory_check.rb"),
          MyRubyCodingAgents::Generated.stamp(File.read(template), style: :toml))
  end

  def in_project(name) = File.join(@project, name)

  def memory(name) = File.join(@notes, "context/agents", name)

  # Every path in the temp folder with its kind and content digest.
  def tree
    Dir.glob("**/*", File::FNM_DOTMATCH, base: @root).sort.map do |name|
      path = File.join(@root, name)
      next [name, "link to #{File.readlink(path)}"] if File.symlink?(path)

      [name, File.file?(path) ? Digest::SHA256.file(path).hexdigest : "folder"]
    end
  end
end
