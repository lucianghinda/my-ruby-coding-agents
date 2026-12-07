# frozen_string_literal: true

require "test_helper"
require "json"

# Checks the files the change-workflow plugin ships and the marketplaces that point at it.
class TestChangeWorkflowPluginFiles < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/change-workflow", __dir__)
  REPO = File.expand_path("../..", __dir__)
  SKILLS = %w[change-spec codebase-research handoff handoff-list handoff-resume open-decision
              retro-session retro-week].freeze
  RETROS = %w[retro-session retro-week].freeze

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

  def test_retros_go_to_the_notes_folder_and_never_into_the_repository
    assert_includes skill_text("retro-session"), "$NOTES_FOLDER/retros/<YYYY-MM-DD>-<topic>-session.md"
    assert_includes skill_text("retro-week"), "$NOTES_FOLDER/retros/<YYYY>-W<NN>.md"
    RETROS.each { |skill| assert_includes skill_text(skill), "Draft only", skill }
  end

  def test_only_the_user_starts_a_retro
    RETROS.each do |skill|
      assert_match(/^disable-model-invocation: true$/, skill_text(skill), skill)
      openai = File.read(File.join(PLUGIN, "skills", skill, "agents/openai.yaml"))
      assert_match(/^policy:\n  allow_implicit_invocation: false$/, openai, skill)
    end
  end

  def test_retros_find_sessions_through_the_digest_script
    assert_includes skill_text("retro-week"), "$PKG/scripts/session_digest.rb"
    assert_includes skill_text("retro-session"), "$PKG/../retro-week/scripts/session_digest.rb"
    assert File.executable?(File.join(PLUGIN, "skills/retro-week/scripts/session_digest.rb"))
    RETROS.each { |skill| assert_includes skill_text(skill), "gem install agent_sessions", skill }
  end

  def test_the_gem_brings_the_digest_dependency
    spec = Gem::Specification.load(File.join(REPO, "my-ruby-coding-agents.gemspec"))
    dependency = spec.runtime_dependencies.find { |dep| dep.name == "agent_sessions" }
    assert dependency, "agent_sessions must be a runtime dependency"
    assert dependency.requirement.satisfied_by?(Gem::Version.new("0.5.0"))
    refute dependency.requirement.satisfied_by?(Gem::Version.new("0.4.1")), "the digest needs agent_sessions 0.5"
  end

  def test_the_readme_credits_the_retro_source_with_its_license
    readme = File.read(File.join(PLUGIN, "README.md"))
    assert_includes readme, "https://github.com/mattpocock/skills"
    assert_includes readme, "Copyright (c) 2026 Matt Pocock"
    assert_includes readme, "MIT License"
    assert_includes skill_text("retro-session"), "Matt Pocock"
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

  def skill_text(skill)
    File.read(File.join(PLUGIN, "skills", skill, "SKILL.md"))
  end

  def hook_commands
    hooks = read_json(PLUGIN, "hooks/hooks.json")["hooks"]
    hooks.values.flatten.flat_map { |group| group["hooks"] }.map { |hook| hook["command"] }
  end

  def read_json(*parts)
    JSON.parse(File.read(File.join(*parts)))
  end
end
