# frozen_string_literal: true

require "yaml"
require_relative "agent_body"

# The agents a session of a space can start as: the plugin's own, then those
# in the space's folder, then the user's. The first one with a name wins, so
# the list shows the same agent a session with that role gets.
class SpaceAgents
  DESCRIPTION = /\A---\r?\n(.*?)\r?\n---\r?\n/m.freeze
  FIRST_SENTENCE = /\A.*?[.!?](?=\s|\z)/.freeze

  def initialize(folder)
    @plugin = AgentBody.new(File.expand_path("..", __dir__))
    @folders = [File.join(folder, ".claude/agents"), File.expand_path("~/.claude/agents")]
  end

  # The role's instructions, or nil when no agent has that name.
  def text(role, env)
    text = @plugin.text_with_memory(role, env)
    return text if text

    path = own_files[role]
    path && "#{File.read(path, encoding: "UTF-8").sub(AgentBody::FRONTMATTER, "").strip}\n"
  end

  def names
    files.keys
  end

  # One line per agent: its name and the first sentence of its description.
  def list
    width = names.map(&:length).max
    files.map { |name, path| "#{name.ljust(width)}  #{summary(path)}".rstrip }
  end

  private

  def files
    @files ||= own_files.merge(@plugin.files).sort.to_h
  end

  # Agent name => file outside the plugin; the space's folder wins over the user's.
  def own_files
    @own_files ||= @folders.reverse.flat_map { |dir| Dir.glob(File.join(dir, "*.md")) }
                           .map { |path| [File.basename(path, ".md"), path] }.to_h
  end

  # Empty when the file has no description that can be read.
  def summary(path)
    data = YAML.safe_load(File.read(path, encoding: "UTF-8")[DESCRIPTION, 1].to_s)
    line = data.is_a?(Hash) ? data["description"].to_s.split.join(" ") : ""
    line[FIRST_SENTENCE] || line
  rescue Psych::Exception
    ""
  end
end
