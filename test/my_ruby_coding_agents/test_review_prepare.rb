# frozen_string_literal: true

require "test_helper"

class TestReviewPrepare < Minitest::Test # rubocop:disable Metrics/ClassLength
  include ReviewHelpers

  Review = MyRubyCodingAgents::Review

  def setup
    @tmp = File.realpath(Dir.mktmpdir("review-prepare-"))
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_counts_added_and_deleted_lines_including_renames_and_binary_files # rubocop:disable Metrics/AbcSize
    repo = review_repo(@tmp, base_files: { "app/old.rb" => "a\nb\nc\n", "README.md" => "one\ntwo\n" })
    git(repo, "mv", "app/old.rb", "app/new.rb")
    write_files(repo, { "README.md" => "one\nthree\nfour\n", "logo.png" => "\x00\x01\x02" })
    commit_all(repo, "Explain the setup\n\nNew users could not start the app.")

    bundle = prepare(repo)

    assert_equal({ "additions" => 2, "deletions" => 1, "total" => 3, "limit" => 150 }, bundle.size)
    renamed = bundle.data["files"].find { |file| file["path"] == "app/new.rb" }
    assert_equal "app/old.rb", renamed["old_path"]
    assert_equal 0, bundle.data["files"].find { |file| file["path"] == "logo.png" }["additions"]
  end

  def test_title_and_description_default_to_the_commit_messages
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a\n\nUsers need a.")
    write_files(repo, { "b.rb" => "2\n" })
    commit_all(repo, "Add b")

    bundle = prepare(repo)

    assert_equal "Add b", bundle.data["title"]
    assert_equal "# Add b\n\nAdd a\n\nUsers need a.\n\nAdd b\n", read(bundle, "description.md")
    assert_includes read(bundle, "diff.patch"), "+++ b/b.rb"
  end

  def test_given_title_description_base_and_folder_win
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "wip")

    bundle = prepare(repo, base: "origin/main", title: "Fix login", description: "Users get logged out.",
                           out: "../bundle")

    assert_equal File.join(@tmp, "bundle"), bundle.dir
    assert_equal bundle.dir, bundle.shown_dir
    assert_equal "# Fix login\n\nUsers get logged out.\n", read(bundle, "description.md")
  end

  def test_the_default_folder_is_ignored_by_git
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")

    bundle = prepare(repo)

    assert_equal "tmp/pr-review/#{bundle.data["head"][0, 12]}", bundle.shown_dir
    assert_empty git(repo, "status", "--porcelain")
    refute bundle.data["dirty"]
  end

  def test_config_and_guidance_come_from_the_base_commit
    repo = review_repo(@tmp, base_files: { ".pr-review.yml" => "size_limit: 2\nguidance: [docs/style.md]\n",
                                           "docs/style.md" => "Use short names.\n",
                                           "docs/design-checklist.md" => "rule 1\n" })
    write_files(repo, { ".pr-review.yml" => "size_limit: 900\n", "docs/style.md" => "Anything goes.\n" })
    commit_all(repo, "Relax the rules")

    bundle = prepare(repo)

    assert_equal 2, bundle.size["limit"]
    assert_equal ["guidance/docs/design-checklist.md", "guidance/docs/style.md"], bundle.guidance
    assert_equal "Use short names.\n", read(bundle, "guidance/docs/style.md")
    assert_equal([".pr-review.yml"], bundle.safety_hits.map { |hit| hit["path"] })
  end

  def test_guidance_in_the_notes_folder_comes_first
    notes = File.join(@tmp, "notes")
    write_files(notes, { "context/design-checklist.md" => "notes rules\n" })
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")

    bundle = Review::Prepare.new(root: repo, notes:).call

    assert_equal ["guidance/notes/design-checklist.md"], bundle.guidance
  end

  def test_the_fallback_copy_fills_only_a_checklist_nobody_else_has
    fallback = File.join(@tmp, "plugin")
    write_files(fallback, { "design-checklist.md" => "plugin design\n",
                            "rails-risk-checklists.md" => "plugin rails\n" })
    repo = review_repo(@tmp, base_files: { "docs/design-checklist.md" => "repo design\n" })
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")

    bundle = Review::Prepare.new(root: repo, notes: "", fallback:).call

    assert_equal ["guidance/docs/design-checklist.md", "guidance/plugin/rails-risk-checklists.md"], bundle.guidance
    assert_equal "plugin rails\n", read(bundle, "guidance/plugin/rails-risk-checklists.md")
  end

  def test_a_fallback_folder_without_the_file_adds_nothing
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")

    bundle = Review::Prepare.new(root: repo, notes: "", fallback: File.join(@tmp, "empty")).call

    assert_empty bundle.guidance
  end

  def test_safety_hits_cover_both_sides_of_a_rename
    repo = review_repo(@tmp, base_files: { "db/migrate/1_create_users.rb" => "x\n", "app/keep.rb" => "y\n" })
    git(repo, "mv", "db/migrate/1_create_users.rb", "app/create_users.rb")
    commit_all(repo, "Move it")

    hits = prepare(repo).safety_hits

    assert_equal [{ "path" => "db/migrate/1_create_users.rb", "pattern" => "db/migrate/**" }], hits
  end

  def test_uncommitted_changes_are_flagged
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")
    write_files(repo, { "a.rb" => "2\n" })

    assert prepare(repo).data["dirty"]
  end

  def test_a_second_prepare_drops_old_results
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")
    bundle = prepare(repo)
    write_result(bundle, "alignment")

    assert_empty Dir.children(File.join(prepare(repo).dir, "results"))
  end

  def test_writes_into_an_existing_empty_folder
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")
    FileUtils.mkdir_p(File.join(repo, "empty"))

    assert_equal "empty", prepare(repo, out: "empty").shown_dir
  end

  def test_refuses_a_folder_that_is_not_a_bundle
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n", "keep/me.txt" => "mine\n" })
    commit_all(repo, "Add a")

    error = assert_raises(Review::Error) { prepare(repo, out: "keep") }
    assert_includes error.message, "not a review bundle"
  end

  def test_fails_without_commits_or_without_a_default_branch
    repo = review_repo(@tmp)
    assert_raises(Review::Error) { prepare(repo) }

    git(repo, "remote", "set-head", "origin", "-d")
    error = assert_raises(Review::Error) { prepare(repo) }
    assert_includes error.message, "pass --base"
  end

  def test_reads_a_checked_out_pull_request_with_gh # rubocop:disable Metrics/AbcSize
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")
    head = git(repo, "rev-parse", "HEAD").strip
    base = git(repo, "rev-parse", "origin/main").strip

    bundle = Review::Prepare.new(root: repo, runner: gh_runner(head, base), notes: "").call(pr_number: 7)

    assert_equal [7, "tmp/pr-review/pr-7", "Fix signup"], [bundle.data["pr"], bundle.shown_dir, bundle.data["title"]]
    assert_equal 1, bundle.size["total"]
    assert_includes read(bundle, "diff.patch"), "+++ b/a.rb"
  end

  def test_refuses_a_pull_request_whose_base_is_not_fetched
    repo = review_repo(@tmp)
    write_files(repo, { "a.rb" => "1\n" })
    commit_all(repo, "Add a")
    runner = gh_runner(git(repo, "rev-parse", "HEAD").strip, "e" * 40)

    error = assert_raises(Review::Error) { Review::Prepare.new(root: repo, runner:, notes: "").call(pr_number: 7) }
    assert_includes error.message, "run git fetch"
  end

  def test_refuses_a_pull_request_that_is_not_checked_out
    repo = review_repo(@tmp)
    runner = gh_runner("f" * 40, "e" * 40)

    error = assert_raises(Review::Error) { Review::Prepare.new(root: repo, runner:, notes: "").call(pr_number: 7) }
    assert_includes error.message, "gh pr checkout 7"
  end

  def test_a_missing_tool_is_an_error
    runner = ->(_argv, _dir) {}

    error = assert_raises(Review::Error) { Review::Prepare.new(root: @tmp, runner:, notes: "").call }
    assert_includes error.message, "git rev-parse HEAD"
  end

  private

  def prepare(repo, **) = Review::Prepare.new(root: repo, notes: "").call(**)

  def read(bundle, name) = File.read(File.join(bundle.dir, name))

  # gh answers from fixtures; git commands run for real.
  def gh_runner(head, base)
    view = JSON.generate("title" => "Fix signup", "body" => "Signup fails for long emails.", "baseRefOid" => base,
                         "headRefOid" => head)
    lambda do |argv, dir|
      next [view, true] if argv[0, 3] == %w[gh pr view]

      MyRubyCodingAgents::Review::Git::RUNNER.call(argv, dir)
    end
  end
end
