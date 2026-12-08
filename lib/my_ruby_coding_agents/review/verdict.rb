# frozen_string_literal: true

require "json"

module MyRubyCodingAgents
  module Review
    # Decides the verdict from the bundle and the check results, in code.
    #
    #   request_changes  a blocking finding in problem_statement, alignment,
    #                    logical_correctness or expert_guidance
    #   needs_human      otherwise, when a result is missing or invalid (fail
    #                    closed), a safety path or change type was hit, or the
    #                    size is over the limit
    #   approve          otherwise: every check passed within the size limit
    #
    # The verdict is local only; nothing is posted anywhere.
    class Verdict
      # status is pass, fail (a blocking finding), needs_human, invalid or skipped.
      Row = Data.define(:check, :status, :findings, :note)

      BLOCKING = %w[problem_statement alignment logical_correctness expert_guidance].freeze
      SKIP_NOTES = { "expert_guidance" => "no guidance files", "safety" => "no change types configured" }.freeze

      def initialize(bundle)
        @bundle = bundle
        @plan = Plan.new(bundle)
      end

      def rows
        @rows ||= [*%w[problem_statement alignment].map { |check| model_row(check) }, logic_row,
                   model_row("expert_guidance"), safety_row, size_row]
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

      # Every logical_correctness run must be valid; their findings add up.
      def logic_row
        runs = @plan.runs.select { |run| run.check == Plan::LOGIC }
        results = runs.map { |run| @plan.result(run) }
        findings = results.flat_map(&:findings)
        status = findings.any?(&:blocker?) ? "fail" : "pass"
        Row.new(check: Plan::LOGIC, status:, findings:, note: "#{runs.size} run(s): #{results.last.summary}")
      rescue ResultFile::Invalid => e
        invalid(Plan::LOGIC, e.message)
      end

      # Paths are matched in code; change types come from the safety model check.
      def safety_row
        model = model_row("safety")
        hits = @bundle.safety_hits.map { |hit| "#{hit["path"]} matches #{hit["pattern"]}" }
        return model if model.status == "invalid"
        return model.with(status: "pass") if hits.empty? && model.status != "fail"

        model.with(status: "needs_human", note: [*hits, model.note].join("; "))
      end

      def size_row
        total = @bundle.size.fetch("total")
        limit = @bundle.size.fetch("limit")
        status = total > limit ? "needs_human" : "pass"
        Row.new(check: "size", status:, findings: [], note: "#{total} changed lines, limit #{limit}")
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
