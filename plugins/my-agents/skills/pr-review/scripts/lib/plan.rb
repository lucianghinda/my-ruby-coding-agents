# frozen_string_literal: true

module MyRubyCodingAgents
  module Review
    # One run of one model check. number counts the logical_correctness runs.
    Run = Data.define(:check, :number)

    # Which model check runs a bundle needs, and the brief for each. Size and
    # safety paths are decided in code and need no run.
    #
    # logical_correctness runs up to logic_runs times in sequence, each run in
    # a fresh context and told what earlier runs found. The next run is due
    # only when the last one found something new.
    class Plan
      LOGIC = "logical_correctness"
      BUSINESS_RULES = "business_rules"
      MODEL_CHECKS = ["problem_statement", "alignment", LOGIC, BUSINESS_RULES, "expert_guidance", "safety"].freeze

      attr_reader :bundle

      def initialize(bundle)
        @bundle = bundle
        @results = {}
      end

      # Every run the review needs, given the results written so far.
      # expert_guidance runs only when there are guidance files, safety only
      # when the config lists change types.
      def runs
        checks = ["problem_statement", "alignment", BUSINESS_RULES]
        checks << "expert_guidance" unless bundle.guidance.empty?
        checks << "safety" unless bundle.config.safety_change_types.empty?
        checks.map { |check| Run.new(check:, number: 1) } + logic_runs
      end

      # Runs whose result file does not exist yet. They can run in parallel.
      def pending = runs.reject { |run| File.exist?(path(run)) }

      def path(run) = bundle.result_path(run.check, run.number)

      # The validated Result, or raises ResultFile::Invalid.
      def result(run)
        @results[run] ||= ResultFile.load(path(run), check: run.check, run: run.number)
      end

      # Findings of the logical_correctness runs before number.
      def already_found(number)
        (1...number).flat_map { |earlier| result(Run.new(check: LOGIC, number: earlier)).findings }
      end

      # The task for one pr-reviewer run.
      def brief(run)
        <<~BRIEF
          Run one check of a local pull request review, as your instructions say.
          Check: #{run.check}#{" (run #{run.number} of at most #{bundle.config.logic_runs})" if run.check == LOGIC}
          Bundle: #{bundle.shown_dir}
          Write your JSON result to #{shown(path(run))} and nothing else.#{already_found_text(run)}
        BRIEF
      end

      # The "already found" part of a later logical_correctness run's brief.
      def already_found_text(run)
        found = run.check == LOGIC ? already_found(run.number) : []
        return "" if found.empty?

        lines = found.map { |finding| "- #{finding.location} (#{finding.severity}) #{finding.problem}" }
        "\nEarlier runs already found these. Do not report them again; look for different problems:\n" \
          "#{lines.join("\n")}"
      end

      private

      def logic_runs
        runs = [Run.new(check: LOGIC, number: 1)]
        limit = bundle.config.logic_runs
        runs << Run.new(check: LOGIC, number: runs.size + 1) while runs.size < limit && new?(runs.last)
        runs
      end

      # True when the run has a valid result with a finding no earlier run had.
      def new?(run)
        earlier = already_found(run.number)
        result(run).findings.any? { |finding| earlier.none? { |old| old.near?(finding) } }
      rescue ResultFile::Invalid
        false
      end

      def shown(file) = file.delete_prefix("#{bundle.root}/")
    end
  end
end
