# frozen_string_literal: true

require "yaml"

module MyRubyCodingAgents
  # Parsed metadata and shared instruction body for one agent template.
  # Models and efforts come from the agent's tier in the Models table.
  class Agent
    FIELDS = %w[name description tier tools].freeze
    REQUIRED_FIELDS = %w[name description tier].freeze
    PLACEHOLDER = /\{\{(\w+)\}\}/

    attr_reader :name, :description, :tier, :tools, :body

    # tier is a Models::Tier.
    def initialize(name:, description:, tier:, tools:, body:)
      @name = name
      @description = description
      @tier = tier
      @tools = Array(tools).flat_map { |tool| tool.to_s.split(/\s*,\s*/) }.freeze if tools
      @body = body.to_s.strip.freeze
      freeze
    end

    def codex_model = tier.codex_model
    def codex_effort = tier.codex_effort
    def claude_model = tier.claude_model
    def claude_effort = tier.claude_effort
    def agy_model = tier.agy_model

    # The agent's line in the `list` command.
    def list_line
      [name, tier.name, "Codex: #{codex_model} (#{codex_effort})", "Claude: #{claude_model} (#{claude_effort})",
       "AGY: #{agy_model}", description].join(" | ")
    end

    # text maps each {{placeholder}} in the description and the body to the
    # words that replace it.
    def self.parse(source, models:, text: {})
      metadata, body = split(source)
      check_fields(metadata.keys.map(&:to_s))
      new(name: metadata["name"], description: fill(metadata["description"].to_s, text),
          tier: models.fetch(metadata["tier"]), tools: metadata["tools"], body: fill(body, text))
    end

    # source with each {{placeholder}} replaced by its words from text.
    # Raises ArgumentError for a placeholder that text has no words for.
    def self.fill(source, text)
      source.gsub(PLACEHOLDER) do
        key = Regexp.last_match(1)
        text.fetch(key) { raise ArgumentError, "no text for {{#{key}}}" }
      end
    end

    # Returns the frontmatter mapping and the body text.
    def self.split(source)
      match = source.match(/\A---\s*\r?\n(.*?)\r?\n---\s*\r?\n(.*)\z/m)
      raise ArgumentError, "agent template must begin with YAML frontmatter" unless match

      metadata = YAML.safe_load(match[1], permitted_classes: [], aliases: false)
      raise ArgumentError, "agent frontmatter must be a mapping" unless metadata.is_a?(Hash)

      [metadata, match[2]]
    rescue Psych::Exception => e
      raise ArgumentError, "invalid agent frontmatter: #{e.message}"
    end
    private_class_method :split

    def self.check_fields(keys)
      unknown = keys - FIELDS
      raise ArgumentError, "unknown agent fields: #{unknown.join(", ")}" unless unknown.empty?

      missing = REQUIRED_FIELDS - keys
      raise ArgumentError, "missing agent fields: #{missing.join(", ")}" unless missing.empty?
    end
    private_class_method :check_fields

    def self.load(path, models:, text: {})
      parse(File.read(path), models:, text:)
    rescue ArgumentError => e
      raise ArgumentError, "#{File.basename(path)}: #{e.message}"
    end
  end
end
