# frozen_string_literal: true

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

# End-to-end check of the bundled review script with plain `ruby`: no gem,
# no bundler. CI runs it on the oldest Ruby the script supports.
#   ruby plugins/my-agents/skills/pr-review/test/review_script_test.rb
class ReviewScriptTest < Minitest::Test
  SCRIPT = File.expand_path("../scripts/review.rb", __dir__)
  CHECKS = %w[problem_statement alignment business_rules expert_guidance safety logical_correctness].freeze

  def setup
    @repo = Dir.mktmpdir("review-script-")
    git("init", "-q", "-b", "main")
    commit("a.rb" => "x = 1\n")
    commit("a.rb" => "x = 1\ny = 2\n")
  end

  def teardown
    FileUtils.rm_rf(@repo)
  end

  def test_prepare_next_and_verdict_approve_with_the_plugin_checklists # rubocop:disable Metrics/AbcSize
    out, status = review("prepare", "--base", "main~1", "--out", "b")
    assert status.success?, out
    assert_includes out, "Guidance: guidance/plugin/design-checklist.md, guidance/plugin/rails-risk-checklists.md"

    out, = review("next", "b")
    assert_equal CHECKS.sort, out.scan(/^Check: (\w+)/).flatten.sort
    CHECKS.each { |check| write_result(check, "pass", []) }
    assert_includes review("next", "b").first, "Every check run has a result"

    out, status = review("verdict", "b")
    assert_equal 0, status.exitstatus, out
    assert_includes out, "Verdict: **approve**"
  end

  def test_a_blocker_requests_changes_and_a_repo_checklist_wins
    commit("docs/design-checklist.md" => "# repo rules\n")
    commit("a.rb" => "x = 1\ny = 2\nz = 3\n")

    out, = review("prepare", "--base", "main~1", "--out", "b")
    assert_includes out, "Guidance: guidance/docs/design-checklist.md, guidance/plugin/rails-risk-checklists.md"

    review("next", "b")
    CHECKS.each { |check| write_result(check, "pass", []) }
    write_result("alignment", "fail", [blocker])
    out, status = review("verdict", "b")
    assert_equal 1, status.exitstatus, out
    assert_includes out, "Verdict: **request_changes**"
  end

  private

  def review(*args)
    Open3.capture2e(RbConfig.ruby, SCRIPT, *args, chdir: @repo)
  end

  def git(*args)
    out, status = Open3.capture2e("git", "-c", "user.name=Test", "-c", "user.email=test@example.com", *args,
                                  chdir: @repo)
    raise "git #{args.join(" ")}: #{out}" unless status.success?
  end

  def commit(files)
    files.each do |path, text|
      FileUtils.mkdir_p(File.dirname(File.join(@repo, path)))
      File.write(File.join(@repo, path), text)
    end
    git("add", "-A")
    git("commit", "-q", "-m", "change #{files.keys.join(", ")}")
  end

  def write_result(check, status, findings)
    result = { "check" => check, "run" => 1, "status" => status, "summary" => "#{check} done", "findings" => findings }
    File.write(File.join(@repo, "b/results/#{check}.1.json"), JSON.generate(result))
  end

  def blocker
    { "path" => "a.rb", "line" => 3, "severity" => "blocker", "problem" => "unrelated change",
      "failure_scenario" => "the diff mixes two changes", "evidence" => "z = 3", "rule" => nil }
  end
end
