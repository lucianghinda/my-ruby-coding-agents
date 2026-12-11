# frozen_string_literal: true

require "fileutils"

module MyRubyCodingAgents
  # The Claude Code agent files a plugin ships, rendered from the bundled
  # templates the same way `install --claude` renders them without
  # NOTES_FOLDER: models from models.yml, no memory line and no hooks.
  # `rake plugin_agents` writes them; a test checks the committed copies.
  module PluginAgents
    module_function

    # File name => content for every bundled agent, sorted by name.
    def files(models = Templates.models)
      Templates.agents(models).to_h { |agent| ["#{agent.name}.md", Renderers.claude(agent)] }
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
