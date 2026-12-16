# frozen_string_literal: true

require "test_helper"

class TestInstaller < Minitest::Test
  include InstallerHelpers

  def test_writes_codex_agents_and_both_marker_blocks_but_no_claude_agent_files
    assert_equal ["write #{CODEX_PATH}", "write AGENTS.md", "write CLAUDE.md"], install
    assert_equal MyRubyCodingAgents::Renderers.codex(@agent), File.read(path(CODEX_PATH))
    assert_includes File.read(path("AGENTS.md")),
                    "#{MyRubyCodingAgents::Installer::START_MARKER}\n## Delegating Rails work"
    refute File.exist?(path(".claude")), "Claude Code agents come from the my-agents plugin"
  end

  def test_claude_only_install_writes_one_file
    assert_equal ["write CLAUDE.md"], install(targets: [:claude])
    assert_equal ["CLAUDE.md"], Dir.children(@dir)
  end

  def test_claude_md_names_agents_with_the_plugin_prefix_and_agents_md_keeps_short_names
    install
    assert_includes File.read(path("CLAUDE.md")), "Use `my-agents:sample_agent`."
    assert_includes File.read(path("AGENTS.md")), "Use `sample_agent`."
  end

  def test_repeat_install_skips_up_to_date_files
    install
    assert_equal ["skip #{CODEX_PATH} (up to date)", "skip AGENTS.md (up to date)", "skip CLAUDE.md (up to date)"],
                 install
  end

  def test_updates_unedited_generated_file_when_template_changes
    install(targets: [:codex], agent: old_agent)
    assert_equal ["update #{CODEX_PATH}", "skip AGENTS.md (up to date)"], install(targets: [:codex])
    assert_equal MyRubyCodingAgents::Renderers.codex(@agent), File.read(path(CODEX_PATH))
  end

  def test_skips_edited_generated_file_and_force_overwrites_it
    install(targets: [:codex])
    File.write(path(CODEX_PATH), File.read(path(CODEX_PATH)).sub("Read the app", "Read my app"))
    assert_includes install(targets: [:codex]), "skip #{CODEX_PATH} (edited; use --force to overwrite)"
    assert_includes File.read(path(CODEX_PATH)), "Read my app"

    assert_includes install(targets: [:codex], force: true), "overwrite #{CODEX_PATH}"
    assert_equal MyRubyCodingAgents::Renderers.codex(@agent), File.read(path(CODEX_PATH))
  end

  def test_skips_file_without_marker_and_force_overwrites_it
    FileUtils.mkdir_p(File.dirname(path(CODEX_PATH)))
    File.write(path(CODEX_PATH), "existing")
    assert_includes install(targets: [:codex]), "skip #{CODEX_PATH} (edited; use --force to overwrite)"
    assert_equal "existing", File.read(path(CODEX_PATH))

    install(targets: [:codex], force: true)
    assert_equal MyRubyCodingAgents::Renderers.codex(@agent), File.read(path(CODEX_PATH))
  end

  def test_dry_run_reports_would_verbs_without_writing
    assert_equal ["would write #{CODEX_PATH}", "would write AGENTS.md"], install(targets: [:codex], dry_run: true)
    refute File.exist?(path(".codex"))
  end

  def test_dry_run_reports_would_update_and_would_overwrite
    install(agent: old_agent)
    assert_includes install(dry_run: true), "would update #{CODEX_PATH}"
    File.write(path(CODEX_PATH), "edited")
    assert_includes install(dry_run: true, force: true), "would overwrite #{CODEX_PATH}"
    assert_equal "edited", File.read(path(CODEX_PATH))
  end

  def test_replaces_existing_marker_block
    File.write(path("AGENTS.md"), "intro\n\n#{MyRubyCodingAgents::Installer::START_MARKER}\nold\n" \
                                  "#{MyRubyCodingAgents::Installer::END_MARKER}\n\noutro\n")
    assert_includes install(targets: [:codex]), "update AGENTS.md"
    result = File.read(path("AGENTS.md"))
    assert_includes result, "intro"
    assert_includes result, "outro"
    assert_includes result, "Delegate clearly."
    refute_includes result, "old"
  end
end
