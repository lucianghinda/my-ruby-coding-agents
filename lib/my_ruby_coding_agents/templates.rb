# frozen_string_literal: true

module MyRubyCodingAgents
  # Loads the bundled templates: the model tier table, the agents, and the
  # delegation instructions.
  module Templates
    ROOT = File.expand_path("../../templates", __dir__)
    AGENTS_DIR = File.join(ROOT, "agents")
    INSTRUCTIONS_PATH = File.join(ROOT, "instructions.md")
    MODELS_PATH = File.join(ROOT, "models.yml")
    ROUTING_PLACEHOLDER = "{{model_routing}}"

    # The words for the placeholders in the agent templates, as `install` writes
    # them. The chief-of-staff plugin renders the same templates with its own
    # words (PluginAgents::TEXT).
    TEXT = {
      "review" => "my-ruby-coding-agents review",
      "review_prepare" => "`my-ruby-coding-agents review prepare`",
      "design_checklist" =>
        "`$NOTES_FOLDER/context/design-checklist.md`, else the project's `docs/design-checklist.md`",
      "rails_risk_checklist" =>
        "`$NOTES_FOLDER/context/rails-risk-checklists.md`, else the project's `docs/rails-risk-checklists.md`"
    }.freeze

    module_function

    def models
      Models.load(MODELS_PATH)
    end

    # Agents sorted by file name, with models resolved from their tiers and
    # the placeholders filled from text.
    def agents(models, text = TEXT)
      Dir.glob(File.join(AGENTS_DIR, "*.md")).sort.map { |path| Agent.load(path, models:, text:) }
    end

    # The template file at path with its placeholders filled from text,
    # for the evaluations that send a template to a model as it is.
    def source(path, text = TEXT)
      Agent.fill(File.read(path), text)
    end

    # Instructions with the routing placeholder replaced by a sentence built
    # from the tier table and the agents' tiers.
    def instructions(models, agents)
      File.read(INSTRUCTIONS_PATH).gsub(ROUTING_PLACEHOLDER, models.routing(agents))
    end
  end
end
