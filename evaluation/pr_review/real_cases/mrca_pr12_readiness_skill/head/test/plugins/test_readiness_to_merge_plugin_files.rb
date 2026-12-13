# frozen_string_literal: true

require "test_helper"
require "json"

# Checks the files the readiness-to-merge plugin ships and the marketplaces that point at it.
class TestReadinessToMergePluginFiles < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/readiness-to-merge", __dir__)
  REPO = File.expand_path("../..", __dir__)
  SKILL = File.join(PLUGIN, "skills/readiness-to-merge/SKILL.md")

  def test_manifests_and_skill_agree_on_the_name
    names = [read_json(PLUGIN, "plugin.json"), read_json(PLUGIN, ".claude-plugin/plugin.json")].map { |m| m["name"] }
    assert_equal %w[readiness-to-merge readiness-to-merge], names
    assert_match(/^name: readiness-to-merge$/, File.read(SKILL))
  end

  def test_skill_never_merges_approves_or_posts
    skill = File.read(SKILL)
    assert_match(/\*\*Never merge\*\*, approve, or enable auto-merge/, skill)
    assert_match(/\*\*Never post\*\*/, skill)
    refute_match(/gh pr (merge|review --approve|comment)/, skill)
  end

  def test_skill_always_runs_the_gems_pr_review
    skill = File.read(SKILL)
    assert_match(/The PR review of this gem, always/, skill)
    assert_match(/review prepare --pr <n>/, skill)
    assert_match(/do not skip this review/, skill)
  end

  def test_skill_names_no_project_of_its_own
    refute_match(/zar|huron|CORE-\d/i, File.read(SKILL))
  end

  def test_marketplaces_list_the_plugin
    claude = read_json(REPO, ".claude-plugin/marketplace.json")["plugins"].map { |p| p["source"] }
    codex = read_json(REPO, ".agents/plugins/marketplace.json")["plugins"].map { |p| p.dig("source", "path") }
    assert_includes claude, "./plugins/readiness-to-merge"
    assert_includes codex, "./plugins/readiness-to-merge"
  end

  private

  def read_json(*parts)
    JSON.parse(File.read(File.join(*parts)))
  end
end
