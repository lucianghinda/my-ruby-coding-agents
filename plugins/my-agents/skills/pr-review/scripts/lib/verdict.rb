# frozen_string_literal: true

require "json"

module MyRubyCodingAgents
  module Review
    # Decides the verdict from the bundle and the check results, in code.
    #
    #   request_changes  a blocking finding in problem_statement, alignment,
    #                    logical_correctness, business_rules or
    #                    expert_guidance, also when
    #                    another result is missing or invalid: a known
    #                    blocker is never hidden
    #   needs_human      otherwise, when a result is missing or invalid (fail
    #                    closed), a safety path or change type was hit, or the
    #                    size is over the limit (not with size_mode: report)
    #   approve          otherwise: every check passed within the size limit
    #
    # The verdict is local only; nothing is posted anywhere.
    class Verdict
      # status is pass, fail (a blocking finding), needs_human, invalid or skipped.
      Row = Data.define(:check, :status, :findings, :note)

      BLOCKING = %w[problem_statement alignment logical_correctness business_rules expert_guidance].freeze
      SKIP_NOTES = { "expert_guidance" => "no guidance files", "safety" => "no change types configured" }.freeze

      def initialize(bundle)
        @bundle = bundle
        @plan = Plan.new(bundle)
      end

      def rows
        @rows ||= [*%w[problem_statement alignment].map { |check| model_row(check) }, logic_row,
                   model_row(Plan::BUSINESS_RULES), model_row("expert_guidance"), safety_row, size_row]
      end

      def verdict
        return "request_changes" if rows.any? { |row| BLOCKING.include?(row.check) && row.status == "fail" }
        return "needs_human" if rows.any? { |row| %w[needs_human invalid].include?(row.status) }

        "approve"
      end

      def to_h
        { "verdict" => verdict, "title" => @bundle.data["title"], "base" => @bundle.data["base"],
          "head" => @bundle.data["head"], "size" => @bundle.size,
          "checks" => rows.map do |row|
            { "check" => row.check, "status" => row.status, "note" => row.note, "findings" => row.findings.map(&:to_h) }
          end }
      end

      # Writes verdict.json and verdict.md into the bundle. Returns the markdown.
      def write
        File.write(File.join(@bundle.dir, "verdict.json"), "#{JSON.pretty_generate(to_h)}\n")
        markdown = to_markdown
        File.write(File.join(@bundle.dir, "verdict.md"), markdown)
        markdown
      end

      def to_markdown
        table = rows.map { |row| "| #{row.check} | #{row.status} | #{row.findings.size} | #{cell(row.note)} |" }
        ["# Review: #{@bundle.data["title"]}", "", "Verdict: **#{verdict}**", "",
         "| Check | Result | Findings | Note |", "| --- | --- | --- | --- |", *table, *details].join("\n") << "\n"
      end

      private

      def model_row(check)
        run = @plan.runs.find { |candidate| candidate.check == check }
        return Row.new(check:, status: "skipped", findings: [], note: SKIP_NOTES.fetch(check)) unless run

        result = @plan.result(run)
        Row.new(check:, status: result.pass? ? "pass" : "fail", findings: result.findings, note: result.summary)
      rescue ResultFile::Invalid => e
        invalid(check, e.message)
      end

      # The findings of every valid logical_correctness run add up. A run that
      # is missing or invalid makes the row invalid (fail closed), unless a
      # valid run holds a blocker: then the row fails and its note names the
      # run, so a known blocker is never hidden.
      def logic_row
        findings = logic_runs.flat_map { |run| valid_findings(run) }
        return logic(findings, @plan.result(logic_runs.last).summary) if broken_logic.empty?
        return invalid(Plan::LOGIC, broken_logic).with(findings:) unless findings.any?(&:blocker?)

        logic(findings, "known blocker, review incomplete: #{broken_logic}")
      end

      def logic(findings, note)
        status = findings.any?(&:blocker?) ? "fail" : "pass"
        Row.new(check: Plan::LOGIC, status:, findings:, note: "#{logic_runs.size} run(s): #{note}")
      end

      def logic_runs = @logic_runs ||= @plan.runs.select { |run| run.check == Plan::LOGIC }

      # The logic runs whose result cannot be used, each with its reason.
      def broken_logic = @broken_logic ||= logic_runs.filter_map { |run| broken_run(run) }.join("; ")

      # Why a run's result cannot be used, or nil when it is valid.
      def broken_run(run)
        @plan.result(run)
        nil
      rescue ResultFile::Invalid => e
        "run #{run.number} #{e.message}"
      end

      def valid_findings(run)
        @plan.result(run).findings
      rescue ResultFile::Invalid
        []
      end

      # Paths are matched in code; change types come from the safety model check.
      def safety_row
        model = model_row("safety")
        hits = @bundle.safety_hits.map { |hit| "#{hit["path"]} matches #{hit["pattern"]}" }
        return model if model.status == "invalid"
        return model.with(status: "pass") if hits.empty? && model.status != "fail"

        model.with(status: "needs_human", note: [*hits, model.note].join("; "))
      end

      # With size_mode: report the size is shown and never changes the verdict.
      def size_row
        total = @bundle.size.fetch("total")
        limit = @bundle.size.fetch("limit")
        report = @bundle.config.size_mode == "report"
        status = total > limit && !report ? "needs_human" : "pass"
        note = "#{total} changed lines, limit #{limit}#{", reported only" if report}"
        Row.new(check: "size", status:, findings: [], note:)
      end

      def invalid(check, reason)
        Row.new(check:, status: "invalid", findings: [], note: "result missing or invalid: #{reason}")
      end

      def details
        rows.reject { |row| row.findings.empty? }.flat_map do |row|
          ["", "## #{row.check}", *row.findings.map { |finding| detail(finding) }]
        end
      end

      def detail(finding)
        rule = finding.rule ? " (#{finding.rule})" : ""
        "\n- `#{finding.location}` #{finding.severity}#{rule}: #{finding.problem}\n  " \
          "Failure: #{finding.failure_scenario}\n  Evidence: #{finding.evidence.strip.gsub(/\s*\n\s*/, " / ")}"
      end

      def cell(text) = text.to_s.gsub("|", "\\|").gsub(/\s*\n\s*/, " ")
    end
  end
end
