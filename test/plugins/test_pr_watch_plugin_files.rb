# frozen_string_literal: true

require "test_helper"
require "json"

# Checks the files the pr-watch plugin ships and the marketplaces that point at it.
class TestPrWatchPluginFiles < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/pr-watch", __dir__)
  REPO = File.expand_path("../..", __dir__)

  def test_manifests_and_skill_agree_on_the_name
    names = [read_json(PLUGIN, "plugin.json"), read_json(PLUGIN, ".claude-plugin/plugin.json")].map { |m| m["name"] }
    assert_equal %w[pr-watch pr-watch], names
    assert_match(/^name: pr-watch$/, File.read(File.join(PLUGIN, "skills/pr-watch/SKILL.md")))
    assert File.executable?(File.join(PLUGIN, "skills/pr-watch/scripts/pr_watch.rb"))
  end

  def test_skill_never_allows_writing_to_github
    allowed = File.read(File.join(PLUGIN, "skills/pr-watch/SKILL.md"))[/^allowed-tools: (.*)$/, 1]
    refute_match(/gh api|gh pr (comment|review|merge|close|edit)|gh run rerun|Bash\(gh \*\)|Write|Edit/, allowed)
  end

  def test_marketplaces_list_the_plugin
    claude = read_json(REPO, ".claude-plugin/marketplace.json")["plugins"].map { |p| p["source"] }
    codex = read_json(REPO, ".agents/plugins/marketplace.json")["plugins"].map { |p| p.dig("source", "path") }
    assert_includes claude, "./plugins/pr-watch"
    assert_includes codex, "./plugins/pr-watch"
  end

  def test_each_marketplace_lists_every_plugin_once
    %w[.claude-plugin/marketplace.json .agents/plugins/marketplace.json].each do |path|
      names = read_json(REPO, path)["plugins"].map { |p| p["name"] }
      assert_equal names.uniq, names, "#{path} lists a plugin twice"
    end
  end

  private

  def read_json(*parts)
    JSON.parse(File.read(File.join(*parts)))
  end
end
