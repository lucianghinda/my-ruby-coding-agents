# frozen_string_literal: true

require_relative 'test_helper'
require 'codebase_research/citations'

class CitationsParseTest < Minitest::Test
  def checker
    @checker ||= CodebaseResearch::Citations.new(repo: '/tmp/nowhere')
  end

  def raws(text)
    checker.parse(text).map(&:raw)
  end

  def test_finds_a_plain_path_and_line
    citation = checker.parse('The check lives at app/models/subscription.rb:412 today.').first

    assert_equal 'app/models/subscription.rb', citation.path
    assert_equal 412, citation.start_line
    assert_nil citation.end_line
    assert_equal 1, citation.doc_line
  end

  def test_finds_a_range
    citation = checker.parse('see lib/a.rb:88-104').first

    assert_equal 88, citation.start_line
    assert_equal 104, citation.end_line
  end

  def test_finds_the_permalink_line_anchor_form
    citation = checker.parse('app/jobs/sync.rb#L57 does the write').first

    assert_equal 'app/jobs/sync.rb', citation.path
    assert_equal 57, citation.start_line
  end

  def test_finds_citations_inside_backticks_and_code_fences
    text = <<~MD
      Called by `packs/billing/app/x.rb:208`.

      ```
        Plans::UpdatePlan#update    packs/plans/app/y.rb:640
      ```
    MD

    assert_equal ['packs/billing/app/x.rb:208', 'packs/plans/app/y.rb:640'],
                 raws(text)
  end

  def test_finds_several_on_one_line
    assert_equal ['a/b.rb:1', 'c/d.rb:22'], raws('both a/b.rb:1 and c/d.rb:22 do it')
  end

  def test_records_the_document_line_number
    text = "first\nsecond\nthird app/x.rb:9\n"

    assert_equal 3, checker.parse(text).first.doc_line
  end

  # Everything below is a false positive that turns a citation check into noise the
  # first time it fires, so each one is pinned.
  def test_ignores_a_clock_time
    assert_empty raws('deployed at 13:02 on Monday')
  end

  def test_ignores_a_ruby_constant_path
    assert_empty raws('Billing::Actions::Reactions handles it')
  end

  def test_ignores_a_version_number
    assert_empty raws('needs ruby 3.4:0 or later')
  end

  def test_ignores_a_host_and_port
    assert_empty raws('the service answers on example.com:8080 in staging')
  end

  def test_ignores_a_url
    assert_empty raws('see https://git.example.org/group/sub/app.git:80 for the remote')
  end

  def test_ignores_a_markdown_link_target
    assert_equal ['app/x.rb:12'], raws('[app/x.rb:12](https://host/blob/abc/app/x.rb:12)')
  end

  def test_normalises_an_absolute_repo_path
    inside = CodebaseResearch::Citations.new(repo: '/repo')

    assert_equal 'app/x.rb', inside.parse('/repo/app/x.rb:3').first.path
  end

  # The abbreviated form the call-graph output prints. It is caught rather than
  # silently ignored, and the basename fallback then suggests the real path.
  def test_catches_an_elided_path
    citation = checker.parse('.../reactions/plan_changed.rb:262').first

    refute_nil citation
    assert_equal 262, citation.start_line
  end
end

class CitationsResolveTest < Minitest::Test
  include CodebaseResearchTestHelpers

  def test_resolves_a_real_line_and_returns_its_text
    with_repo do |repo|
      checker = CodebaseResearch::Citations.new(repo: repo)
      result = checker.resolve(checker.parse('at app/models/subscription.rb:4')).first

      assert_equal :ok, result.status
      assert_equal '# subscription line 4', result.text
    end
  end

  def test_flags_a_line_past_the_end_of_the_file
    with_repo do |repo|
      checker = CodebaseResearch::Citations.new(repo: repo)
      result = checker.resolve(checker.parse('at app/models/subscription.rb:900')).first

      assert_equal :line_out_of_range, result.status
      assert_includes result.detail, '12 lines'
    end
  end

  def test_flags_a_file_that_does_not_exist
    with_repo do |repo|
      checker = CodebaseResearch::Citations.new(repo: repo)
      result = checker.resolve(checker.parse('at app/models/invented.rb:3')).first

      assert_equal :missing_file, result.status
    end
  end

  # The most common real failure: an agent cites the basename and drops the
  # directory. Recovering it is worth more than reporting "no such file".
  def test_suggests_the_real_path_when_only_the_directory_is_wrong
    with_repo do |repo|
      checker = CodebaseResearch::Citations.new(repo: repo)
      result = checker.resolve(checker.parse('at models/subscription.rb:4')).first

      assert_equal :wrong_path, result.status
      assert_includes result.detail, 'app/models/subscription.rb'
    end
  end

  def test_resolves_against_a_commit_when_asked
    with_repo do |repo|
      sha = IO.popen(['git', '-C', repo, 'rev-parse', 'HEAD'], &:read).strip
      File.write(File.join(repo, 'app/models/subscription.rb'), "only one line now\n")

      at_commit = CodebaseResearch::Citations.new(repo: repo, at: sha)
      worktree = CodebaseResearch::Citations.new(repo: repo)
      citation = 'at app/models/subscription.rb:4'

      assert_equal :ok, at_commit.resolve(at_commit.parse(citation)).first.status
      assert_equal :line_out_of_range, worktree.resolve(worktree.parse(citation)).first.status
    end
  end
end

# The defect that survives every other check: the line exists, so the citation looks
# verified, and it is one or two lines off. Two independent review passes found five of
# these in a document this script had just reported as clean.
class CitationsOffByOneTest < Minitest::Test
  include CodebaseResearchTestHelpers

  MIGRATION = <<~RUBY
    # frozen_string_literal: true

    class AddAutoRenewEnabledToSubscriptions < ActiveRecord::Migration[7.2]
      def change
        add_column(
          :recurring_plans,
          :auto_renew_enabled,
          :boolean,
          default: false,
          null: false
        )
      end
    end
  RUBY

  def with_migration
    with_repo(files: { 'db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb' => MIGRATION }) do |repo|
      yield repo, CodebaseResearch::Citations.new(repo: repo)
    end
  end

  def mismatches(checker, text)
    checker.token_mismatches(text, checker.resolve(checker.parse(text)))
  end

  def test_reports_a_claim_whose_word_is_on_the_line_above
    with_migration do |_, checker|
      text = 'The column was added to `recurring_plans` — ' \
             '`db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb:7`.'
      found = mismatches(checker, text)

      assert_equal 1, found.size
      assert_equal 'recurring_plans', found.first.token
      assert_equal 6, found.first.found_at
    end
  end

  def test_says_nothing_when_the_word_is_on_the_cited_line
    with_migration do |_, checker|
      text = 'The column was added to `recurring_plans` — ' \
             '`db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb:6`.'

      assert_empty mismatches(checker, text)
    end
  end

  # Rails names `Subscription` after `subscription.rb`, so flagging that overlap would fire on
  # almost every model citation in every document.
  def test_ignores_a_word_that_is_part_of_the_file_name
    with_migration do |_, checker|
      text = 'It does not touch `subscriptions` — ' \
             '`db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb:6`.'

      assert_empty mismatches(checker, text)
    end
  end

  # A sentence with two citations must not check every word against both, or it
  # reports four findings for one problem and gets ignored.
  def test_attributes_each_word_to_the_citation_nearest_it
    with_migration do |_, checker|
      text = 'The table is `recurring_plans` (`db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb:6`) ' \
             'and the default is `auto_renew_enabled` ' \
             '(`db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb:7`).'

      assert_empty mismatches(checker, text)
    end
  end

  def test_a_fully_qualified_name_matches_a_bare_definition
    files = { 'app/x.rb' => "# typed: strict\nmodule Foo\n  def self.active_for?(a:)\n    true\n  end\nend\n" }
    with_repo(files: files) do |repo|
      checker = CodebaseResearch::Citations.new(repo: repo)

      assert_empty mismatches(checker, '`Foo.active_for?` returns a boolean — `app/x.rb:3`.')
    end
  end

  # Grouping claims only on blank lines merges a whole numbered walk into one claim,
  # and then every word in the walk is checked against every citation in it.
  def test_numbered_list_items_are_separate_claims
    with_migration do |_, checker|
      path = 'db/migrate/20260714_add_auto_renew_enabled_to_subscriptions.rb'
      text = "## How it works today\n" \
             "1. The table is `recurring_plans` — `#{path}:6`.\n" \
             "2. The column is `auto_renew_enabled` — `#{path}:7`.\n"

      assert_empty mismatches(checker, text)
    end
  end
end

class CitationsTopOfFileTest < Minitest::Test
  include CodebaseResearchTestHelpers

  def resolve(repo, text)
    checker = CodebaseResearch::Citations.new(repo: repo)
    [checker, checker.resolve(checker.parse(text))]
  end

  def test_flags_a_citation_to_the_top_of_a_long_file
    with_repo(files: { 'app/models/subscription.rb' => "# typed: false\n#{"  # line\n" * 80}" }) do |repo|
      checker, results = resolve(repo, 'the model is `Subscription` — `app/models/subscription.rb:1`')

      assert_equal 1, checker.top_of_file_citations(results).size
    end
  end

  def test_leaves_a_short_file_alone
    with_repo(files: { 'config/tiny.rb' => "Foo = 1\nBar = 2\n" }) do |repo|
      checker, results = resolve(repo, 'defined at `config/tiny.rb:1`')

      assert_empty checker.top_of_file_citations(results)
    end
  end

  def test_leaves_a_range_alone_because_the_range_is_the_point
    with_repo(files: { 'app/models/subscription.rb' => "# typed: false\n#{"  # line\n" * 80}" }) do |repo|
      checker, results = resolve(repo, 'the header is `app/models/subscription.rb:1-12`')

      assert_empty checker.top_of_file_citations(results)
    end
  end
end

class CitationsHeuristicsTest < Minitest::Test
  def checker
    @checker ||= CodebaseResearch::Citations.new(repo: '/tmp/nowhere')
  end

  def test_reports_a_path_named_without_a_line
    found = checker.file_only_mentions('the wiring is in config/subscribers.yml somewhere')

    assert_equal [[1, 'config/subscribers.yml']], found
  end

  def test_does_not_report_a_path_that_has_a_line
    assert_empty checker.file_only_mentions('the wiring is in config/subscribers.yml:31')
  end

  def test_reports_a_long_bullet_with_no_citation_and_no_label
    text = "## How it works today\n" \
           "- The renewal service writes the row and then enqueues the notification job for later.\n"

    assert_equal 1, checker.uncited_bullets(text).size
  end

  def test_accepts_a_bullet_that_cites
    text = "## How it works today\n" \
           "- The renewal service writes the row then enqueues the job — `app/services/x.rb:71`.\n"

    assert_empty checker.uncited_bullets(text)
  end

  def test_accepts_a_bullet_that_carries_an_evidence_label
    text = "## How it works today\n" \
           "- The nightly job runs at 02:00 in production — UNVERIFIED, no schedule file was found.\n"

    assert_empty checker.uncited_bullets(text)
  end

  def test_leaves_open_questions_alone
    text = "## Open questions\n" \
           "- Does a subscription inherit its account's setting when nobody has ever set it explicitly?\n"

    assert_empty checker.uncited_bullets(text)
  end

  # Citations wrap onto the next line constantly. Checking line by line reported
  # almost every bullet in a well-cited document, which is how a check gets ignored.
  def test_accepts_a_bullet_whose_citation_wrapped_onto_the_next_line
    text = <<~MD
      ## How it works today
      - The column is `NOT NULL` with a default of `false`, so every existing row already has a
        value — `db/migrate/20260714140836_add_auto_renew_enabled_to_subscriptions.rb:11`.
    MD

    assert_empty checker.uncited_bullets(text)
  end

  def test_still_catches_a_wrapped_bullet_that_cites_nothing
    text = <<~MD
      ## How it works today
      - The column is NOT NULL with a default of false, so every existing row already has a
        value, which means the backfill has nothing to do.
    MD

    assert_equal 1, checker.uncited_bullets(text).size
  end

  def test_a_numbered_walk_step_counts_as_a_bullet
    text = "## How it works today\n" \
           "1. The service writes the row and then enqueues the notification job for later on.\n"

    assert_equal 1, checker.uncited_bullets(text).size
  end

  # Every research document explains its own citation format. Resolving the example
  # produces a broken-citation report on a good document, every run.
  def test_the_format_example_is_a_placeholder_not_a_citation
    text = '- `path/to/file.rb:88` — somebody opened that line and it says this.'

    assert_empty checker.parse(text)
    assert_equal ['path/to/file.rb:88'], checker.placeholders(text).map(&:raw)
  end

  def test_a_placeholder_is_not_reported_as_a_file_only_mention
    assert_empty checker.file_only_mentions('see path/to/file.rb for the shape')
  end
end
