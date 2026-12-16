# frozen_string_literal: true

require "test_helper"

# Installing with a notes folder: the Codex memory line, no Claude Code agent
# files or hook script, idempotency and the shared context import.
class TestMemoryInstall < Minitest::Test
  include InstallerHelpers
  include MemoryHelpers
  include CLIHelpers

  def test_install_writes_no_claude_agent_file_and_no_hook_script
    assert_equal ["write #{CODEX_PATH}", "write AGENTS.md", "write CLAUDE.md"], install_with_notes
    refute File.exist?(path(".claude")), "the my-agents plugin ships the agents and gives them their memory"
  end

  def test_a_second_install_skips_everything_and_status_is_clean
    install_with_notes
    assert(install_with_notes.all? { |line| line.start_with?("skip ") })
    assert status_with_notes
  end

  def test_install_leaves_the_claude_files_of_an_older_version_as_they_are
    old = [CLAUDE_PATH, SCRIPT].to_h { |name| [path(name), "written by an older version\n"] }
    old.each do |file, text|
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, text)
    end
    lines = planned(%i[codex claude]).install(out: StringIO.new, force: true)
    assert_equal 3, lines, "the old files are not planned"
    old.each { |file, text| assert_equal text, File.read(file) }
  end

  def test_a_new_notes_folder_marks_agent_files_outdated_not_edited
    install_with_notes
    @notes_dir = File.join(@dir, "other-notes")
    assert_includes install_with_notes, "update #{CODEX_PATH}"
  end

  def test_claude_md_imports_the_shared_context_once_it_exists
    install_with_notes
    refute_includes File.read(path("CLAUDE.md")), "index.md"
    note("context/index.md", "# Shared\n")
    assert_includes install_with_notes, "update CLAUDE.md"
    assert_includes File.read(path("CLAUDE.md")),
                    "\n\n@#{notes_dir}/context/index.md\n#{MyRubyCodingAgents::Installer::END_MARKER}"
    refute_includes File.read(path("AGENTS.md")), "index.md"
  end

  def test_agents_md_imported_by_claude_md_gets_no_index_import
    note("context/index.md", "# Shared\n")
    File.write(path("CLAUDE.md"), "@AGENTS.md\n")
    install_with_notes(targets: [:claude])
    refute_includes File.read(path("AGENTS.md")), "index.md"
  end

  def test_claude_md_linked_to_agents_md_gets_no_index_import
    note("context/index.md", "# Shared\n")
    File.write(path("AGENTS.md"), "Project\n")
    File.symlink(path("AGENTS.md"), path("CLAUDE.md"))
    install_with_notes(targets: [:claude])
    refute_includes File.read(path("AGENTS.md")), "index.md"
  end

  def test_codex_only_install_writes_no_hook_script
    refute_includes install_with_notes(targets: [:codex]), "write #{SCRIPT}"
    assert_includes File.read(path(CODEX_PATH)), memory_path
  end

  def test_cli_install_notes_a_missing_notes_folder_on_stderr
    _code, _out, err = Dir.chdir(@dir) { run_cli("install", "--dry-run", "--claude") }
    assert_equal "#{MyRubyCodingAgents::CLI::MEMORY_NOTE}\n", err
  end

  def test_cli_install_uses_the_notes_folder_from_the_environment
    ENV["NOTES_FOLDER"] = notes_dir
    _code, _out, err = run_cli("install", @dir)
    assert_empty err
    assert_includes File.read(path(".codex/agents/rails-explorer.toml")),
                    "@#{notes_dir}/context/agents/rails-explorer.md"
    refute File.exist?(path(".claude"))
  ensure
    ENV.delete("NOTES_FOLDER")
  end
end
