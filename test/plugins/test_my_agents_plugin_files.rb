# frozen_string_literal: true

require "test_helper"
require "json"

# Checks the files the my-agents plugin ships and the marketplaces that point at it.
class TestMyAgentsPluginFiles < Minitest::Test
  PLUGIN = File.expand_path("../../plugins/my-agents", __dir__)
  REPO = File.expand_path("../..", __dir__)
  AGENTS = File.join(PLUGIN, "agents")
  SKILL_DIR = File.join(PLUGIN, "skills/route")
  SKILL = File.join(SKILL_DIR, "SKILL.md")
  # Words the skill puts in backticks that are not agents: a skill and a command.
  NOT_AGENTS = %w[pr-review ruby].freeze

  def test_committed_agents_match_the_renderer
    expected = MyRubyCodingAgents::PluginAgents.files
    assert_equal expected.keys.sort, Dir.children(AGENTS).sort, "run `bundle exec rake plugin_agents`"
    expected.each do |name, content|
      assert_equal content, File.read(File.join(AGENTS, name)), "#{name} is stale; run `bundle exec rake plugin_agents`"
    end
  end

  def test_committed_review_script_and_checklists_match_the_renderer
    MyRubyCodingAgents::PluginFiles.files.each do |path, content|
      assert_equal content, File.read(File.join(PLUGIN, path)), "#{path} is stale; run `bundle exec rake plugin_agents`"
    end
    lib = Dir.children(File.join(PLUGIN, "skills/pr-review/scripts/lib")).map { |name| File.basename(name, ".rb") }
    assert_equal MyRubyCodingAgents::PluginFiles::REVIEW_FILES.sort, lib.sort
  end

  def test_plugin_ships_every_agent_the_installer_writes
    installed = MyRubyCodingAgents::Templates.agents(MyRubyCodingAgents::Templates.models).map(&:name)
    assert_equal installed.sort, Dir.children(AGENTS).map { |file| File.basename(file, ".md") }.sort
  end

  # A plugin agent names its memory file by $NOTES_FOLDER, never by the
  # absolute path the gem's memory line holds, and carries no hooks: the
  # plugin's hooks/hooks.json gives it the memory.
  def test_plugin_agents_carry_a_memory_line_without_an_absolute_path_and_no_hooks
    Dir.glob(File.join(AGENTS, "*.md")).each do |path|
      text = File.read(path)
      refute_match(/^hooks:/, text, path)
      assert_includes text, "Your memory file is `$NOTES_FOLDER/context/agents/#{File.basename(path)}`.", path
      refute_includes text, MyRubyCodingAgents::Templates::ROUTING_PLACEHOLDER, path
    end
  end

  def test_manifests_name_the_plugin_with_the_first_version
    manifests = [read_json(PLUGIN, "plugin.json"), read_json(PLUGIN, ".claude-plugin/plugin.json")]
    assert_equal([%w[my-agents 0.6.11]] * 2, manifests.map { |m| [m["name"], m["version"]] })
  end

  def test_skill_has_its_name_and_a_codex_interface
    assert_match(/^name: route$/, File.read(SKILL))
    assert File.file?(File.join(SKILL_DIR, "agents/openai.yaml"))
  end

  # Every lowercase word in backticks in the skill is an agent the plugin
  # ships, named in full (`my-agents:<name>`), except the words listed in
  # NOT_AGENTS. Claude Code rejects the short name of a plugin agent.
  def test_skill_names_only_agents_the_plugin_ships
    words = File.read(SKILL).scan(/`((?:my-agents:)?[a-z]+(?:-[a-z]+)*)`/).flatten.uniq
    full, short = words.partition { |word| word.start_with?("my-agents:") }
    assert_empty short - NOT_AGENTS, "name a plugin agent in full: `my-agents:<name>`"
    assert_equal shipped_agents.sort, full.map { |word| word.delete_prefix("my-agents:") }.sort
  end

  def test_pr_review_skill_starts_the_agent_by_its_full_name
    skill = File.read(File.join(PLUGIN, "skills/pr-review/SKILL.md"))
    assert_includes skill, "Start one `my-agents:pr-reviewer` per brief"
    assert_equal 1, skill.scan("`pr-reviewer`").length, "the short name appears once, where the skill explains it"
  end

  def test_skill_is_draft_only
    skill = File.read(SKILL)
    assert_includes skill, "never sends, posts, pushes or merges"
    assert_includes skill, "Never send, post, comment, push or merge"
    refute_match(/gh pr (merge|review|comment)|git push/, skill)
  end

  def test_skill_evals_have_triggers_and_a_near_miss
    evals = read_json(SKILL_DIR, "evals/evals.json")["evals"]
    triggers = evals.select { |e| e["should_trigger"] }
    assert_operator triggers.length, :>=, 2
    assert_includes evals.map { |e| e["should_trigger"] }, false
    triggers.each { |e| assert_includes shipped_agents, e["expected_agent"], e["id"] }
  end

  def test_pr_review_and_setup_skills_have_a_name_an_interface_and_evals
    %w[pr-review setup].each do |name|
      dir = File.join(PLUGIN, "skills", name)
      assert_match(/^name: #{name}$/, File.read(File.join(dir, "SKILL.md")))
      assert File.file?(File.join(dir, "agents/openai.yaml")), name
      triggers = read_json(dir, "evals/evals.json")["evals"].map { |e| e["should_trigger"] }
      assert_equal [false, true], triggers.uniq.sort_by(&:to_s), name
    end
  end

  def test_setup_checks_the_ruby_the_review_script_needs
    check = File.read(File.join(PLUGIN, "skills/setup/scripts/check.rb"))
    assert_includes check, %(MINIMUM_RUBY = "#{MyRubyCodingAgents::PluginFiles::MINIMUM_RUBY}")
  end

  def test_claude_manifest_and_marketplace_entry_depend_on_change_workflow
    entry = read_json(REPO, ".claude-plugin/marketplace.json")["plugins"].find { |p| p["name"] == "my-agents" }
    assert_equal ["change-workflow"], read_json(PLUGIN, ".claude-plugin/plugin.json")["dependencies"]
    assert_equal ["change-workflow"], entry["dependencies"]
  end

  def test_marketplaces_list_the_plugin
    claude = read_json(REPO, ".claude-plugin/marketplace.json")["plugins"].map { |p| p["source"] }
    codex = read_json(REPO, ".agents/plugins/marketplace.json")["plugins"].map { |p| p.dig("source", "path") }
    assert_includes claude, "./plugins/my-agents"
    assert_includes codex, "./plugins/my-agents"
  end

  def test_claude_marketplace_renames_the_old_plugin_name
    marketplace = read_json(REPO, ".claude-plugin/marketplace.json")
    assert_equal({ "chief-of-staff" => "my-agents" }, marketplace["renames"])
    assert_includes marketplace["plugins"].map { |p| p["name"] }, "my-agents"
  end

  private

  def shipped_agents
    Dir.children(AGENTS).map { |file| File.basename(file, ".md") }
  end

  def read_json(*parts)
    JSON.parse(File.read(File.join(*parts)))
  end
end
