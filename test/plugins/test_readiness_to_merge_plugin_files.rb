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
    assert_match(/do not skip this review/, skill)
  end

  # `review prepare --pr` needs HEAD to be the pushed head; step 1 commits locally first.
  def test_skill_reviews_the_local_branch_with_the_pull_requests_text
    skill = File.read(SKILL)
    assert_includes skill, "my-ruby-coding-agents review prepare --base origin/<base>"
    assert_includes skill, %(--title "$(gh pr view <n> --json title --jq .title)" --description-file "$body")
    refute_match(/run `my-ruby-coding-agents review prepare --pr/, skill)
  end

  def test_skill_takes_the_verdict_again_after_the_fixes
    skill = File.read(SKILL)
    assert_includes skill, "## PR review again, on what will be pushed"
    assert_includes skill, "Never `Ready` unless the PR review taken after the fixes says `approve`"
    %w[approve request_changes needs_human].each { |verdict| assert_match(/^- `#{verdict}`/, skill) }
  end

  def test_skill_rewrites_history_from_the_merge_base_without_an_editor
    skill = File.read(SKILL)
    assert_includes skill, "base=$(git merge-base HEAD origin/<base>)"
    assert_includes skill, %(GIT_SEQUENCE_EDITOR="cp <todo file>" git rebase -i "$base")
    refute_match(/rebase -i( --autosquash)? origin/, skill)
    refute_match(/git commit --fixup=reword/, skill)
    assert_includes skill, %(`git diff "$old" HEAD` must print nothing)
  end

  def test_skill_evals_cover_the_fixed_steps_and_a_near_miss
    evals = read_json(PLUGIN, "skills/readiness-to-merge/evals/evals.json")
    assert_equal "readiness-to-merge", evals["skill_name"]
    assert_equal [false, true], evals["evals"].map { |e| e["should_trigger"] }.uniq.sort_by(&:to_s)
    assert_includes evals["evals"].map { |e| e["id"] }, "review-after-local-fixes"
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
