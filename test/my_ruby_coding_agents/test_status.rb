# frozen_string_literal: true

require "test_helper"

class TestStatus < Minitest::Test
  include InstallerHelpers

  def test_reports_missing_files
    clean, lines = status
    refute clean
    assert_equal ["missing       #{CODEX_PATH}", "missing block AGENTS.md", "missing block CLAUDE.md"], lines
  end

  def test_claude_status_checks_only_the_guide_block
    assert_equal [false, ["missing block CLAUDE.md"]], status(targets: [:claude])
    install(targets: [:claude])
    assert_equal [true, ["up to date    CLAUDE.md"]], status(targets: [:claude])
  end

  def test_reports_up_to_date_after_install
    install
    clean, lines = status
    assert clean
    assert(lines.all? { |line| line.start_with?("up to date ") }, lines.inspect)
  end

  def test_reports_outdated_and_edited_files
    install(agent: old_agent)
    @instructions = "New guide."
    clean, lines = status
    refute clean
    assert_equal ["outdated      #{CODEX_PATH}", "outdated      AGENTS.md", "outdated      CLAUDE.md"], lines

    File.write(path(CODEX_PATH), "edited")
    assert_equal "edited        #{CODEX_PATH}", status.last.first
  end

  def test_treats_import_as_clean
    install(targets: [:codex])
    File.write(path("CLAUDE.md"), "@AGENTS.md\n")
    install(targets: [:claude])
    clean, lines = status
    assert clean, lines.inspect
    assert_includes lines, "skipped       CLAUDE.md (imports AGENTS.md)"
  end
end
