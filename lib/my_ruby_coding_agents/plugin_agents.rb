# frozen_string_literal: true

require "fileutils"

module MyRubyCodingAgents
  # The Claude Code agent files a plugin ships, rendered from the bundled
  # templates: models from models.yml and no hooks. `install` writes no
  # Claude Code agent files, so these are the only ones. Each body starts with
  # a line that names the agent's memory file, for when the plugin's
  # SubagentStart hook gave the agent no memory. An agent name in backticks
  # gets the plugin prefix.
  # `rake plugin_agents` writes them; a test checks the committed copies.
  module PluginAgents
    ROOT = "${CLAUDE_PLUGIN_ROOT}"
    # Claude Code names a plugin's agent `<plugin>:<agent>` and rejects the
    # short name, so a plugin agent names another agent in full.
    PLUGIN = "my-agents"
    PREFIX = "#{PLUGIN}:".freeze

    # The plugin's words for the template placeholders: the review command is
    # the plugin's script, and each checklist falls back to the plugin's copy.
    # Claude Code replaces ${CLAUDE_PLUGIN_ROOT} in a plugin agent's body.
    TEXT = {
      "review" => "ruby \"#{ROOT}/#{PluginFiles::SCRIPT}\"",
      "review_prepare" => "`review.rb prepare` (the pr-review skill)",
      "design_checklist" => "#{Templates::TEXT["design_checklist"]}, " \
                            "else the plugin's copy `#{ROOT}/#{PluginFiles::CHECKLIST_DIR}/design-checklist.md`",
      "rails_risk_checklist" => "#{Templates::TEXT["rails_risk_checklist"]}, " \
                                "else the plugin's copy `#{ROOT}/#{PluginFiles::CHECKLIST_DIR}/rails-risk-checklists.md`"
    }.freeze

    module_function

    # File name => content for every bundled agent, sorted by name.
    def files(models = Templates.models)
      agents = Templates.agents(models, TEXT)
      names = agents.map(&:name)
      agents.to_h { |agent| ["#{agent.name}.md", full_names(Renderers.claude(with_memory_line(agent)), names)] }
    end

    # The first line of a plugin agent's body. The path is not absolute as in
    # the gem's memory line: a plugin is the same on every machine, so the
    # agent resolves NOTES_FOLDER itself.
    def memory_line(name)
      "Your memory file is `$NOTES_FOLDER/context/agents/#{name}.md`. When you start as a sub-agent, a hook of " \
        "this plugin gives you its text, or its path when the text is long, or tells you that you have none yet. If " \
        "you received none of these, read that file yourself, fully, and each file it imports with an `@path` " \
        "line, before anything else. If `NOTES_FOLDER` is not set or you cannot find the file, continue without it."
    end

    # agent with the memory line before its body.
    def with_memory_line(agent)
      Agent.new(name: agent.name, description: agent.description, tier: agent.tier, tools: agent.tools,
                body: "#{memory_line(agent.name)}\n\n#{agent.body}")
    end

    # text with the plugin prefix before each agent name in backticks:
    # `rails-implementer` becomes `my-agents:rails-implementer`.
    def full_names(text, names)
      text.gsub(/`(#{Regexp.union(names)})`/) { "`#{PREFIX}#{Regexp.last_match(1)}`" }
    end

    # Writes every agent file into dir and removes the .md files no template
    # produces any more. Returns the names of the removed files.
    def write(dir, models = Templates.models)
      expected = files(models)
      FileUtils.mkdir_p(dir)
      expected.each { |name, content| File.write(File.join(dir, name), content) }
      stale = Dir.children(dir).grep(/\.md\z/) - expected.keys
      stale.each { |name| File.delete(File.join(dir, name)) }
      stale.sort
    end
  end
end
