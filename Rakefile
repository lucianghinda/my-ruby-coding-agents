# frozen_string_literal: true

require "bundler/gem_tasks"
require "fileutils"
require "minitest/test_task"
require "rbconfig"
require "rubocop/rake_task"
require "yard"
require "branchproof/rake_task"

ROOT = File.expand_path(__dir__)

Minitest::TestTask.create
RuboCop::RakeTask.new

# Wipe doc/ first so deleted classes leave no stale Markdown behind.
YARD::Rake::YardocTask.new do |task|
  task.before = -> { FileUtils.rm_rf(File.join(ROOT, "doc")) }
end

desc "Generate Markdown API documentation and the LLM index"
task docs: :yard do
  sh RbConfig.ruby, File.join(ROOT, "bin/generate_llm.rb")
end

# Reports decisions in lib/ that the tests do not fully exercise.
Branchproof::RakeTask.new(:branchproof) do |task|
  task.sources = ["lib/**/*.rb"]
  task.project = "ruby"
  task.framework = "minitest"
  task.missing_only = true
  task.minimum = %w[decision=100 mcdc=100 decision_table=100]
end

# The change-workflow skills keep their own Minitest suites next to their scripts.
desc "Run the change-workflow skills' own tests"
task :skills do
  Dir[File.join(ROOT, "plugins/change-workflow/skills/*/test/*_test.rb")].each do |file|
    sh RbConfig.ruby, "-I#{File.dirname(file)}", file
  end
end

# The chief-of-staff plugin ships the bundled agents, the review script and
# the two checklists. They are generated from templates/agents/,
# lib/my_ruby_coding_agents/review/ and docs/, and committed; a test fails
# when they drift.
desc "Render the bundled agents, review script and checklists into the chief-of-staff plugin"
task :plugin_agents do
  $LOAD_PATH.unshift(File.join(ROOT, "lib"))
  require "my_ruby_coding_agents"

  plugin = File.join(ROOT, "plugins/chief-of-staff")
  removed = MyRubyCodingAgents::PluginAgents.write(File.join(plugin, "agents")) +
            MyRubyCodingAgents::PluginFiles.write(plugin)
  puts "wrote #{plugin}#{" (removed #{removed.join(", ")})" unless removed.empty?}"
end

task default: %i[test skills rubocop]
