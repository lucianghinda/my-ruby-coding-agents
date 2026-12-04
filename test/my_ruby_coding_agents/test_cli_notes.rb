# frozen_string_literal: true

require "test_helper"

# The notes command: checks NOTES_FOLDER and, with --init, creates its subfolders.
class TestCLINotes < Minitest::Test
  include CLIHelpers

  def setup
    @home = File.realpath(Dir.mktmpdir)
    @saved = ENV.to_h.slice("HOME", "NOTES_FOLDER", "CODEX_HOME", "CLAUDE_CONFIG_DIR")
    ENV["HOME"] = @home
    ENV["NOTES_FOLDER"] = File.join(@home, "notes")
    ENV.delete("CODEX_HOME")
    ENV.delete("CLAUDE_CONFIG_DIR")
  end

  def teardown
    @saved.each_key { |key| ENV.delete(key) }
    %w[HOME NOTES_FOLDER CODEX_HOME CLAUDE_CONFIG_DIR].each { |key| ENV[key] = @saved[key] }
    FileUtils.remove_entry(@home)
  end

  def test_init_creates_subfolders_and_reports_the_remaining_codex_step
    code, out, = run_cli("notes", "--codex", "--init")
    assert_equal 1, code
    assert_includes out, "create #{@home}/notes/open-decisions"
    assert_includes out, "create #{@home}/notes/retros"
    assert_includes out, "- Codex's sandbox blocks writes"
  end

  def test_ok_when_every_check_passes
    FileUtils.mkdir_p(File.join(@home, "notes"))
    FileUtils.mkdir_p(File.join(@home, ".codex"))
    File.write(File.join(@home, ".codex/config.toml"), "writable_roots = [\"#{@home}/notes\"]\n")
    code, out, = run_cli("notes", "--codex")
    assert_equal [0, "Notes folder: OK\n"], [code, out]
  end

  def test_help_and_directory_argument
    assert_equal 0, run_cli("notes", "--help").first
    code, _out, err = run_cli("notes", "some/dir")
    assert_equal 2, code
    assert_includes err, "notes takes no directory"
  end
end
