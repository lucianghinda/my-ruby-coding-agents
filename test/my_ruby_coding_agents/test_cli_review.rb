# frozen_string_literal: true

require "test_helper"

class TestCLIReview < Minitest::Test
  include CLIHelpers
  include ReviewHelpers

  def setup
    @tmp = File.realpath(Dir.mktmpdir("cli-review-"))
    @repo = review_repo(@tmp)
    write_files(@repo, { "app/a.rb" => "1\n" })
    commit_all(@repo, "Add a\n\nUsers need a.")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_prepare_next_and_verdict_from_the_command_line # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    code, out, = in_repo { run_cli("review", "prepare") }
    assert_equal 0, code
    dir = out[/^Bundle: (.*)$/, 1]
    assert_includes out, "Size: 1 changed lines (+1 -0), limit 150"
    assert_includes out, "Safety paths hit: none"

    code, out, = in_repo { run_cli("review", "next", dir) }
    assert_equal 0, code
    assert_equal 5, out.scan("--- brief").size

    pass_all(MyRubyCodingAgents::Review::Bundle.open(File.join(@repo, dir)))
    _, out, = in_repo { run_cli("review", "next", dir) }
    assert_includes out, "Every check run has a result"

    code, out, = in_repo { run_cli("review", "verdict", dir) }
    assert_equal [0, true], [code, out.include?("Verdict: **approve**")]
  end

  def test_verdict_exits_one_when_not_approved
    in_repo { run_cli("review", "prepare", "--out", "tmp/r") }

    code, out, = in_repo { run_cli("review", "verdict", "tmp/r") }

    assert_equal [1, true], [code, out.include?("Verdict: **needs_human**")]
  end

  def test_prepare_reads_the_description_file_and_warns_about_uncommitted_changes
    write_files(@repo, { "Gemfile" => "source \"https://rubygems.org\"\n" })
    commit_all(@repo, "Add a Gemfile")
    write_files(@repo, { "desc.md" => "Signup breaks.\n", "app/a.rb" => "2\n" })

    _, out, err = in_repo { run_cli("review", "prepare", "--title", "Fix signup", "--description-file", "desc.md") }

    assert_includes File.read(File.join(@repo, out[/^Bundle: (.*)$/, 1], "description.md")), "Signup breaks."
    assert_includes err, "uncommitted changes"
    assert_includes out, "Guidance: none"
    assert_includes out, "Safety paths hit: Gemfile"
  end

  def test_help_usage_errors_and_a_missing_bundle # rubocop:disable Metrics/AbcSize
    assert_equal 0, run_cli("review").first
    assert_equal 0, run_cli("review", "--help").first
    assert_equal 2, run_cli("review", "approve").first
    assert_equal 2, in_repo { run_cli("review", "prepare", "extra") }.first
    assert_equal 2, run_cli("review", "next").first

    code, _, err = run_cli("review", "verdict", File.join(@tmp, "none"))
    assert_equal 1, code
    assert_includes err, "run `review prepare` first"
  end

  def test_a_given_program_name_and_guidance_fallback
    fallback = File.join(@tmp, "plugin")
    write_files(fallback, { "rails-risk-checklists.md" => "plugin rails\n" })

    code, out, = review("prepare", "--out", "tmp/r", fallback:)
    assert_equal 0, code
    assert_includes out, "Guidance: guidance/plugin/rails-risk-checklists.md"
    assert_includes out, "Next: ruby review.rb next tmp/r"
    assert_includes review("next", "tmp/r")[1], "Then run `ruby review.rb next tmp/r` again."
    assert_includes review("--help")[1], "Usage: ruby review.rb <step> [options]"
  end

  private

  def in_repo(&) = Dir.chdir(@repo, &)

  def review(*argv, fallback: nil)
    out = StringIO.new
    err = StringIO.new
    code = in_repo do
      MyRubyCodingAgents::Review::Command.new(argv, out:, err:, program: "ruby review.rb",
                                                    guidance_fallback: fallback).run
    end
    [code, out.string, err.string]
  end
end
