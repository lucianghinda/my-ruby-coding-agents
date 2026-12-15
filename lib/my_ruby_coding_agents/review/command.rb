# frozen_string_literal: true

require "optparse"

module MyRubyCodingAgents
  module Review
    # The `review` command: prepare a bundle, list the check runs still due,
    # and decide the verdict.
    class Command
      # How the gem runs this command. The my-agents plugin's script
      # passes its own `ruby <path>` instead.
      PROGRAM = "my-ruby-coding-agents review"

      USAGE = <<~TEXT
        Usage: %<program>s <step> [options]

        Steps:
          prepare [--pr N] [--base REF] [--title TEXT] [--description-file FILE] [--out DIR]
                         Write the review bundle for pull request N (read with gh;
                         check it out first) or for the commits from the merge
                         base with REF (default: origin's default branch) to HEAD.
                         Default DIR: tmp/pr-review/<pr-N or head>
          next DIR       Print a brief for each pr-reviewer run still due
          verdict DIR    Decide the verdict; write verdict.json and verdict.md

        Settings come from .pr-review.yml as of the base commit. Nothing is
        posted to GitHub. verdict exits 0 on approve and 1 otherwise.
      TEXT

      # guidance_fallback is a folder with copies of the guidance files, read
      # when neither the notes folder nor the repository has one.
      def initialize(argv, out:, err:, runner: Git::RUNNER, program: PROGRAM, guidance_fallback: nil) # rubocop:disable Metrics/ParameterLists
        @argv = argv
        @out = out
        @err = err
        @runner = runner
        @program = program
        @guidance_fallback = guidance_fallback
      end

      def run
        case (step = @argv.shift)
        when "prepare" then prepare
        when "next" then next_runs
        when "verdict" then verdict
        else usage(step)
        end
      rescue Error => e
        @err.puts(e.message)
        1
      end

      private

      # Exit 0 when help was asked for, 2 for an unknown step.
      def usage(step)
        @out.puts(format(USAGE, program: @program))
        [nil, "--help", "-h"].include?(step) ? 0 : 2
      end

      def prepare
        options = prepare_options
        root = Git.new(Dir.pwd, runner: @runner).run("git", "rev-parse", "--show-toplevel").strip
        bundle = Prepare.new(root:, runner: @runner, fallback: @guidance_fallback).call(**options)
        report_prepared(bundle)
        0
      end

      def prepare_options # rubocop:disable Metrics/AbcSize
        options = {}
        OptionParser.new do |opts|
          opts.on("--pr N", Integer) { |value| options[:pr_number] = value }
          opts.on("--base REF") { |value| options[:base] = value }
          opts.on("--title TEXT") { |value| options[:title] = value }
          opts.on("--description-file FILE") { |value| options[:description] = File.read(value) }
          opts.on("--out DIR") { |value| options[:out] = value }
        end.parse!(@argv)
        raise ArgumentError, "prepare takes no arguments besides its options" unless @argv.empty?

        options
      end

      def report_prepared(bundle) # rubocop:disable Metrics/AbcSize
        size = bundle.size
        @out.puts("Bundle: #{bundle.shown_dir}",
                  "Size: #{size["total"]} changed lines (+#{size["additions"]} -#{size["deletions"]}), " \
                  "limit #{size["limit"]}",
                  "Safety paths hit: #{list(bundle.safety_hits.map { |hit| hit["path"] })}",
                  "Guidance: #{list(bundle.guidance)}")
        @err.puts("warning: uncommitted changes; the checks read the working tree") if bundle.data["dirty"]
        @out.puts("Next: #{@program} next #{bundle.shown_dir}")
      end

      def list(items) = items.empty? ? "none" : items.join(", ")

      # The plugin agent has a prefix in Claude Code; Codex and the gem's files do not.
      START_REVIEWERS = "Start one pr-reviewer per brief (my-agents:pr-reviewer when the agent comes from the " \
                        "Claude Code plugin), each with a fresh context; they can run in parallel."

      def next_runs
        plan = Plan.new(Bundle.open(bundle_dir))
        pending = plan.pending
        if pending.empty?
          @out.puts("Every check run has a result. Next: #{@program} verdict #{plan.bundle.shown_dir}")
        else
          @out.puts("#{START_REVIEWERS} Then run `#{@program} next #{plan.bundle.shown_dir}` again.")
          pending.each_with_index { |run, index| @out.puts("", "--- brief #{index + 1} ---", plan.brief(run)) }
        end
        0
      end

      def verdict
        decision = Verdict.new(Bundle.open(bundle_dir))
        @out.puts(decision.write)
        decision.verdict == "approve" ? 0 : 1
      end

      def bundle_dir
        dir = @argv.shift
        raise ArgumentError, "give the bundle folder" unless dir

        File.expand_path(dir)
      end
    end
  end
end
