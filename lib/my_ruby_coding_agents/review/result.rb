# frozen_string_literal: true

require "json"

module MyRubyCodingAgents
  module Review
    # One finding of a check, at path:line. path is relative to the
    # repository root, or description.md for the pull request text.
    Finding = Data.define(:path, :line, :severity, :problem, :failure_scenario, :evidence, :rule) do
      def blocker? = severity == "blocker"
      def location = "#{path}:#{line}"

      # True when other points at the same path within two lines.
      def near?(other) = path == other.path && (line - other.line).abs <= 2

      def to_h
        { "path" => path, "line" => line, "severity" => severity, "problem" => problem,
          "failure_scenario" => failure_scenario, "evidence" => evidence, "rule" => rule }
      end
    end

    # The JSON result one check run writes. Its fixed schema:
    #
    #   { "check": "<check name>", "run": 1, "status": "pass" | "fail",
    #     "summary": "<one line>",
    #     "findings": [{ "path": "app/models/user.rb", "line": 12,
    #                    "severity": "blocker" | "should" | "nit",
    #                    "problem": "...", "failure_scenario": "...",
    #                    "evidence": "<the quoted code or text>",
    #                    "rule": "<rule 4, a change type, or null>" }] }
    #
    # status must be "fail" exactly when a finding is a blocker.
    Result = Data.define(:check, :run, :status, :summary, :findings) do
      def pass? = status == "pass"
    end

    # Reads and validates result files. Anything off the schema is invalid,
    # and an invalid result never lets a review pass.
    module ResultFile
      class Invalid < StandardError; end

      SEVERITIES = %w[blocker should nit].freeze
      STATUSES = %w[pass fail].freeze
      TEXT_FIELDS = %w[problem failure_scenario evidence].freeze
      FINDING_KEYS = %w[path line severity rule].freeze + TEXT_FIELDS
      KEYS = %w[check run status summary findings].freeze

      # The rules a finding must meet, each with the reason it is invalid.
      FINDING_CHECKS = {
        "finding path must be a string" => ->(item) { item["path"].is_a?(String) && !item["path"].empty? },
        "finding line must be a positive number" => ->(item) { item["line"].is_a?(Integer) && item["line"].positive? },
        "finding severity must be #{SEVERITIES.join(", ")}" => ->(item) { SEVERITIES.include?(item["severity"]) },
        "finding needs #{TEXT_FIELDS.join(", ")}" => lambda do |item|
          TEXT_FIELDS.all? { |key| item[key].is_a?(String) && !item[key].strip.empty? }
        end,
        "finding rule must be a string or null" => ->(item) { item["rule"].nil? || item["rule"].is_a?(String) }
      }.freeze

      module_function

      # Raises Invalid with the reason when the file is missing or off the schema.
      def load(path, check:, run:)
        raise Invalid, "missing" unless File.file?(path)

        parse(File.read(path), check:, run:)
      end

      def parse(text, check:, run:) # rubocop:disable Metrics/AbcSize
        data = JSON.parse(text)
        expect(data.is_a?(Hash) && data.keys.sort == KEYS.sort, "keys must be #{KEYS.join(", ")}")
        expect(data["check"] == check && data["run"] == run, "expected check #{check} run #{run}")
        expect(STATUSES.include?(data["status"]) && data["summary"].is_a?(String), "bad status or summary")
        result(data, findings(data["findings"]))
      rescue JSON::ParserError => e
        raise Invalid, "not JSON: #{e.message.lines.first.strip}"
      end

      def result(data, findings)
        expect((data["status"] == "fail") == findings.any?(&:blocker?),
               "status must be fail exactly when a finding is a blocker")
        Result.new(check: data["check"], run: data["run"], status: data["status"], summary: data["summary"],
                   findings:)
      end

      def findings(list)
        expect(list.is_a?(Array), "findings must be a list")
        list.map { |item| finding(item) }
      end

      def finding(item)
        expect(item.is_a?(Hash) && (item.keys - FINDING_KEYS).empty?, "finding keys must be #{FINDING_KEYS.join(", ")}")
        FINDING_CHECKS.each { |reason, valid| expect(valid.call(item), reason) }
        Finding.new(**FINDING_KEYS.to_h { |key| [key.to_sym, item[key]] })
      end

      def expect(condition, reason)
        raise Invalid, reason unless condition
      end
    end
  end
end
