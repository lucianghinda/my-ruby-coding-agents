# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class TestPluginAgents < Minitest::Test
  def test_files_render_every_bundled_agent_without_memory
    files = MyRubyCodingAgents::PluginAgents.files
    agent = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).first
    assert_equal MyRubyCodingAgents::Renderers.claude(agent), files.fetch("#{agent.name}.md")
  end

  def test_write_creates_the_folder_and_removes_stale_agent_files
    Dir.mktmpdir do |root|
      dir = File.join(root, "agents")
      FileUtils.mkdir_p(dir)
      File.write(File.join(dir, "retired_agent.md"), "old")
      File.write(File.join(dir, "notes.txt"), "kept")

      assert_equal ["retired_agent.md"], MyRubyCodingAgents::PluginAgents.write(dir)
      assert_equal (MyRubyCodingAgents::PluginAgents.files.keys + ["notes.txt"]).sort, Dir.children(dir).sort
    end
  end

  def test_write_into_a_current_folder_removes_nothing
    Dir.mktmpdir do |dir|
      MyRubyCodingAgents::PluginAgents.write(dir)
      assert_empty MyRubyCodingAgents::PluginAgents.write(dir)
    end
  end
end
