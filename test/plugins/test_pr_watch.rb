# frozen_string_literal: true

require "test_helper"
require "json"
require "open3"
require_relative "../../plugins/pr-watch/skills/pr-watch/scripts/pr_watch"

# Drives the PR watcher with GraphQL pages built here, never with gh.
class TestPrWatch < Minitest::Test
  SCRIPT = File.expand_path("../../plugins/pr-watch/skills/pr-watch/scripts/pr_watch.rb", __dir__)
  URL = "https://github.com/acme/app/pull/1"

  def test_first_run_records_a_baseline_and_reports_a_summary
    Dir.mktmpdir do |dir|
      out = run_script(dir, page(pr(ci: "FAILURE", mergeable: "CONFLICTING")))
      assert_equal "Watching 1 open PRs (1 with failing CI, 1 with conflicts, 0 with changes requested). " \
                   "Changes show from the next run.\n", out
      assert_equal "No changes in 1 open PRs.\n", run_script(dir, page(pr(ci: "FAILURE", mergeable: "CONFLICTING")))
    end
  end

  def test_reports_new_activity_from_others_but_not_from_me
    was = pr(comments: [note("c1", "ana")])
    now = pr(comments: [note("c1", "ana"), note("c2", "bob"), note("c3", "me"), note("c4", "bob")],
             reviews: [note("r1", "ana", "state" => "CHANGES_REQUESTED")],
             threads: [[note("t1", "cid")]])
    texts = events(was, now).map { |e| e["text"] }
    assert_equal ["2 new comments from bob", "1 new review-thread reply from cid", "review changes requested by ana"],
                 texts
  end

  def test_ci_turning_red_names_the_failing_checks_and_green_again_is_reported
    red = pr(ci: "FAILURE", checks: [{ "name" => "test", "conclusion" => "FAILURE" },
                                     { "context" => "lint", "state" => "ERROR" },
                                     { "name" => "build", "conclusion" => "SUCCESS" }])
    assert_equal ["CI failing: lint, test"], texts(pr(ci: "PENDING"), red)
    assert_equal ["CI passing again"], texts(red, pr(ci: "SUCCESS"))
    assert_empty events(pr(ci: nil), pr(ci: "SUCCESS")), "a first CI result is not news"
    assert_empty events(pr(ci: "SUCCESS"), pr(ci: "PENDING"))
  end

  def test_conflict_counts_only_after_a_known_mergeable_state
    assert_equal ["merge conflict"], texts(pr(mergeable: "MERGEABLE"), pr(mergeable: "CONFLICTING"))
    assert_empty events(pr(mergeable: "UNKNOWN"), pr(mergeable: "CONFLICTING"))
  end

  def test_unknown_mergeability_keeps_the_last_known_value
    old = { URL => snapshot_of(pr(mergeable: "MERGEABLE")) }
    now = { URL => snapshot_of(pr(mergeable: "UNKNOWN")), "other" => snapshot_of(pr(mergeable: "UNKNOWN")) }
    PrWatch.carry_known(old, now)
    assert_equal(%w[MERGEABLE UNKNOWN], now.values.map { |p| p["mergeable"] })
  end

  def test_review_decision_and_pushes_by_others
    was = pr(head: "a1", head_author: "me")
    now = pr(head: "b2", head_author: "bob", decision: "APPROVED")
    assert_equal ["review decision: approved", "new commits by bob"], texts(was, now)
    assert_empty events(pr(head: "a1", head_author: "me"), pr(head: "b2", head_author: "me"))
    assert_empty events(pr(head: nil), pr(head: "b2", head_author: "bob"))
  end

  def test_a_pr_that_left_the_open_list_is_reported_closed
    gone = PrWatch.diff({ URL => snapshot_of(pr) }, {})
    assert_equal([["closed", "no longer open (merged or closed)"]], gone.map { |e| [e["kind"], e["text"]] })
  end

  def test_json_output_and_paging
    Dir.mktmpdir do |dir|
      run_script(dir, page(pr))
      second = page(pr(comments: [note("c9", "ana")]))
      out = run_script(dir, [second.first, page(pr(url: "https://github.com/acme/app/pull/2")).first], "--json")
      assert_equal(["1 new comment from ana"], JSON.parse(out).map { |e| e["text"] })
    end
  end

  def test_notify_uses_the_first_available_tool
    calls = []
    fake = lambda do |*args, **_opts|
      calls << args
      args[0..1] == %w[which notify-send]
    end
    PrWatch::Report.stub(:system, fake) { PrWatch.notify([{ "repo" => "acme/app", "text" => "CI failing: test" }]) }
    assert_equal ["notify-send", "1 PR update", "acme/app: CI failing: test"], calls.last
  end

  private

  def run_script(dir, pages, *flags)
    input = File.join(dir, "pages.json")
    File.write(input, JSON.generate(pages))
    out, status = Open3.capture2e(RbConfig.ruby, SCRIPT, "--input", input, "--state", File.join(dir, "s.json"), *flags)
    assert status.success?, out
    out
  end

  def texts(was, now)
    events(was, now).map { |event| event["text"] }
  end

  def events(was, now)
    PrWatch.diff({ URL => snapshot_of(was) }, { URL => snapshot_of(now) })
  end

  def snapshot_of(node)
    PrWatch.snapshot(page(node)).fetch(node["url"])
  end

  def page(*nodes)
    [{ "viewer" => { "login" => "me" }, "search" => { "pageInfo" => { "hasNextPage" => false }, "nodes" => nodes } }]
  end

  def note(id, login, extra = {})
    { "id" => id, "url" => "#{URL}##{id}", "author" => { "login" => login } }.merge(extra)
  end

  # rubocop:disable Metrics/ParameterLists, Naming/MethodParameterName
  def pr(url: URL, ci: "SUCCESS", checks: [], mergeable: "MERGEABLE", decision: nil, head: "a1", head_author: "me",
         comments: [], reviews: [], threads: [])
    commit = { "oid" => head, "author" => { "user" => head_author && { "login" => head_author } },
               "statusCheckRollup" => ci && { "state" => ci, "contexts" => { "nodes" => checks } } }
    { "url" => url, "title" => "Fix it", "isDraft" => false, "mergeable" => mergeable, "reviewDecision" => decision,
      "repository" => { "nameWithOwner" => "acme/app" }, "comments" => { "nodes" => comments },
      "reviews" => { "nodes" => reviews },
      "reviewThreads" => { "nodes" => threads.map { |c| { "comments" => { "nodes" => c } } } },
      "commits" => { "nodes" => [{ "commit" => commit }] } }
  end
  # rubocop:enable Metrics/ParameterLists, Naming/MethodParameterName
end
