# frozen_string_literal: true

require "yaml"

module MyRubyCodingAgents
  module Review
    # The review settings from .pr-review.yml at the repository root, with
    # defaults for every missing key. Read from the base commit, so a change
    # cannot loosen the rules it is reviewed by.
    class Config
      FILE = ".pr-review.yml"

      # Paths a reviewer never approves alone. Each group is a kind of change
      # that is hard to undo or reaches outside the code:
      SAFETY_PATHS = [
        # schema and data changes, which a revert does not roll back
        "db/migrate/**", "db/schema.rb", "db/structure.sql",
        # secrets
        "config/credentials*", "config/credentials/**", "config/master.key", "**/.env*",
        # dependencies: new code from outside the repository
        "Gemfile", "Gemfile.lock", "*.gemspec",
        # CI, which runs with repository secrets and write tokens
        ".github/workflows/**",
        # the rules the reviewers follow
        FILE, "AGENTS.md", "CLAUDE.md", "docs/design-checklist.md", "docs/rails-risk-checklists.md"
      ].freeze

      SAFETY_CHANGE_TYPES = [
        "authentication, authorization or access rules",
        "deleting or rewriting stored data",
        "what a customer is charged, paid or refunded",
        "secrets, keys or encryption"
      ].freeze

      GUIDANCE = ["docs/design-checklist.md", "docs/rails-risk-checklists.md"].freeze

      DEFAULTS = { "size_limit" => 150, "size_mode" => "gate", "logic_runs" => 3, "safety_paths" => SAFETY_PATHS,
                   "safety_change_types" => SAFETY_CHANGE_TYPES, "guidance" => [] }.freeze

      # gate: a diff over size_limit needs a person. report: the size is only shown.
      SIZE_MODES = %w[gate report].freeze

      GLOB_FLAGS = File::FNM_PATHNAME | File::FNM_DOTMATCH | File::FNM_EXTGLOB

      attr_reader :size_limit, :size_mode, :logic_runs, :safety_paths, :safety_change_types, :guidance

      # text is the YAML file content, or nil when the file does not exist.
      # Raises ArgumentError on unknown keys or values of the wrong type.
      def self.parse(text)
        settings = YAML.safe_load(text.to_s, permitted_classes: [], aliases: false)
        settings ||= {}
        raise ArgumentError, "#{FILE} must be a mapping" unless settings.is_a?(Hash)

        unknown = settings.keys - DEFAULTS.keys
        raise ArgumentError, "#{FILE}: unknown keys: #{unknown.join(", ")}" unless unknown.empty?

        new(**DEFAULTS.merge(settings).transform_keys(&:to_sym))
      rescue Psych::Exception => e
        raise ArgumentError, "#{FILE}: #{e.message}"
      end

      # guidance is the list of extra guidance files, on top of GUIDANCE.
      # size_mode defaults to gate, so a bundle written before the key reads.
      def initialize(size_limit:, logic_runs:, safety_paths:, # rubocop:disable Metrics/ParameterLists
                     safety_change_types:, guidance:, size_mode: "gate")
        @size_limit = whole(size_limit, "size_limit", min: 1)
        @size_mode = mode(size_mode)
        @logic_runs = whole(logic_runs, "logic_runs", min: 1)
        @safety_paths = strings(safety_paths, "safety_paths")
        @safety_change_types = strings(safety_change_types, "safety_change_types")
        @guidance = strings(guidance, "guidance")
        freeze
      end

      # The first safety pattern that matches path, or nil.
      def safety_pattern(path)
        safety_paths.find { |pattern| glob(pattern).any? { |form| File.fnmatch?(form, path, GLOB_FLAGS) } }
      end

      def to_h
        { "size_limit" => size_limit, "size_mode" => size_mode, "logic_runs" => logic_runs,
          "safety_paths" => safety_paths, "safety_change_types" => safety_change_types, "guidance" => guidance }
      end

      private

      # A trailing /** also matches files in nested folders.
      def glob(pattern)
        pattern.end_with?("/**") ? [pattern, "#{pattern}/*"] : [pattern]
      end

      def whole(value, key, min:)
        return value if value.is_a?(Integer) && value >= min

        raise ArgumentError, "#{FILE}: #{key} must be a whole number of at least #{min}"
      end

      def mode(value)
        return value if SIZE_MODES.include?(value)

        raise ArgumentError, "#{FILE}: size_mode must be gate or report"
      end

      def strings(value, key)
        return value.dup.freeze if value.is_a?(Array) && value.all?(String)

        raise ArgumentError, "#{FILE}: #{key} must be a list of strings"
      end
    end
  end
end
