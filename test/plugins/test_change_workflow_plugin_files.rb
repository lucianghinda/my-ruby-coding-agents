# frozen_string_literal: true

require "test_helper"
require "json"

# Checks the files the change-workflow plugin ships and the marketplaces that point at it.
class TestChangeWorkflowPluginFiles < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/change-workflow", __dir__)
  REPO = File.expand_path("../..", __dir__)
  SKILLS = %w[change-spec codebase-research handoff handoff-list handoff-resume open-decision].freeze

  def test_both_manifests_name_the_plugin_with_one_version
    codex = read_json(PLUGIN, "plugin.json")
    claude = read_json(PLUGIN, ".claude-plugin/plugin.json")
    assert_equal %w[change-workflow change-workflow], [codex["name"], claude["name"]]
    assert_equal codex["version"], claude["version"]
  end

  def test_every_skill_has_a_matching_name_and_a_codex_interface
    assert_equal SKILLS, Dir.children(File.join(PLUGIN, "skills")).sort
    SKILLS.each do |skill|
      text = File.read(File.join(PLUGIN, "skills", skill, "SKILL.md"))
      assert_match(/^name: #{skill}$/, text)
      assert File.file?(File.join(PLUGIN, "skills", skill, "agents/openai.yaml")), "#{skill} has no openai.yaml"
    end
  end

  def test_skills_write_to_the_notes_folder_and_never_assume_one
    SKILLS.each do |skill|
      text = File.read(File.join(PLUGIN, "skills", skill, "SKILL.md"))
      assert_includes text, "${NOTES_FOLDER:?", "#{skill} must stop when NOTES_FOLDER is not set"
    end
  end

  def test_marketplaces_list_the_plugin
    claude = read_json(REPO, ".claude-plugin/marketplace.json")["plugins"]
    codex = read_json(REPO, ".agents/plugins/marketplace.json")["plugins"]
    assert_includes claude.map { |p| p["source"] }, "./plugins/change-workflow"
    assert_includes codex.map { |p| p.dig("source", "path") }, "./plugins/change-workflow"
  end

  def test_handoffs_go_to_the_notes_folder_and_never_into_the_repository
    %w[handoff handoff-list handoff-resume].each do |skill|
      text = File.read(File.join(PLUGIN, "skills", skill, "SKILL.md"))
      assert_includes text, "$NOTES/handoffs", skill
      refute_match(%r{docs/handoffs|rubypowers:}, text, skill)
    end
  end

  def test_hooks_run_around_compaction_only
    hooks = read_json(PLUGIN, "hooks/hooks.json")["hooks"]
    assert_equal %w[PreCompact SessionStart], hooks.keys.sort
    assert_equal "compact", hooks["SessionStart"].first["matcher"]
    assert File.executable?(File.join(PLUGIN, "scripts/handoff_hook.rb"))
  end

  def test_each_hook_runs_the_handoff_script_with_its_event
    commands = hook_commands
    assert_equal %w[pre_compact session_start], commands.map { |command| command.split.last }.sort
    commands.each { |command| assert_includes command, "${CLAUDE_PLUGIN_ROOT}/scripts/handoff_hook.rb" }
  end

  private

  def hook_commands
    hooks = read_json(PLUGIN, "hooks/hooks.json")["hooks"]
    hooks.values.flatten.flat_map { |group| group["hooks"] }.map { |hook| hook["command"] }
  end

  def read_json(*parts)
    JSON.parse(File.read(File.join(*parts)))
  end
end
