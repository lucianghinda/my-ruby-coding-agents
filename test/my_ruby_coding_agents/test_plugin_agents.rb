# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class TestPluginAgents < Minitest::Test
  def test_files_render_every_bundled_agent_without_memory
    files = MyRubyCodingAgents::PluginAgents.files
    agents = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models,
                                                  MyRubyCodingAgents::PluginAgents::TEXT)
    agents.each { |agent| assert_equal MyRubyCodingAgents::Renderers.claude(agent), files.fetch("#{agent.name}.md") }
  end

  def test_pr_reviewer_points_at_the_plugin_script_and_the_gem_keeps_its_command
    plugin = MyRubyCodingAgents::PluginAgents.files.fetch("pr_reviewer.md")
    assert_includes plugin, '`ruby "${CLAUDE_PLUGIN_ROOT}/skills/pr-review/scripts/review.rb" prepare`'
    assert_includes plugin, "on a bundle from `review.rb prepare` (the pr-review skill)"
    refute_includes plugin, "my-ruby-coding-agents review"
    assert_includes gem_body("pr_reviewer"), "`my-ruby-coding-agents review prepare`"
  end

  def test_template_source_fills_the_gem_words_for_the_evaluations
    path = File.join(MyRubyCodingAgents::Templates::AGENTS_DIR, "pr_reviewer.md")
    source = MyRubyCodingAgents::Templates.source(path)
    assert_includes source, "on a bundle from `my-ruby-coding-agents review prepare`"
    refute_match(/\{\{\w+\}\}/, source)
  end

  def test_plugin_checklists_fall_back_to_the_plugin_copy_after_notes_and_docs
    plugin = MyRubyCodingAgents::PluginAgents.files.fetch("rails_implementer.md")
    assert_includes plugin, "`$NOTES_FOLDER/context/design-checklist.md`, else the project's " \
                            "`docs/design-checklist.md`, else the plugin's copy " \
                            "`${CLAUDE_PLUGIN_ROOT}/checklists/design-checklist.md`"
    refute_includes gem_body("rails_implementer"), "CLAUDE_PLUGIN_ROOT"
  end

  def test_no_placeholder_is_left_in_any_rendering
    gem = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models)
    renderings = gem.flat_map { |agent| [MyRubyCodingAgents::Renderers.claude(agent), MyRubyCodingAgents::Renderers.codex(agent)] }
    (renderings + MyRubyCodingAgents::PluginAgents.files.values).each { |text| refute_match(/\{\{\w+\}\}/, text) }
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

  private

  def gem_body(name)
    MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).find { |agent| agent.name == name }.body
  end
end
