# frozen_string_literal: true

require "test_helper"

# Installing agents with memory: the hook script, idempotency and the shared
# context import.
class TestMemoryInstall < Minitest::Test
  include InstallerHelpers
  include MemoryHelpers
  include CLIHelpers

  def test_install_writes_the_hook_script_the_agents_run
    assert_includes install_with_notes, "write #{SCRIPT}"
    assert_includes File.read(path(CLAUDE_PATH)), "#{path(SCRIPT)} stop #{memory_path}"
    assert_equal :unmodified, MyRubyCodingAgents::Generated.status(File.read(path(SCRIPT)))
  end

  def test_a_second_install_skips_everything_and_status_is_clean
    install_with_notes
    assert(install_with_notes.all? { |line| line.start_with?("skip ") })
    assert status_with_notes
  end

  def test_an_edited_hook_script_is_kept_like_an_edited_agent
    install_with_notes
    File.write(path(SCRIPT), "# mine\n", mode: "a")
    assert_includes install_with_notes, "skip #{SCRIPT} (edited; use --force to overwrite)"
  end

  def test_a_new_notes_folder_marks_agent_files_outdated_not_edited
    install_with_notes
    @notes_dir = File.join(@dir, "other-notes")
    assert_includes install_with_notes, "update #{CLAUDE_PATH}"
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
    _code, out, err = Dir.chdir(@dir) { run_cli("install", "--dry-run", "--claude") }
    assert_empty err
    assert_includes out, "would write #{SCRIPT}"
  ensure
    ENV.delete("NOTES_FOLDER")
  end
end
