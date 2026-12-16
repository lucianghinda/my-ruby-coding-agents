# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "my_ruby_coding_agents"

require "minitest/autorun"

# Tests that need a notes folder set their own; the one in your shell must not leak in.
ENV.delete("NOTES_FOLDER")

# No test may write to your real home: `install --user` and `cleanup --user`
# use the tool homes. Every test runs with an empty temp folder as HOME, also
# a test that forgets to set its own.
require "tmpdir"
TEST_HOME = Dir.mktmpdir("my-ruby-coding-agents-test-home")
ENV.update("HOME" => TEST_HOME, "CODEX_HOME" => nil, "CLAUDE_CONFIG_DIR" => nil)
Minitest.after_run { FileUtils.remove_entry(TEST_HOME) }
require_relative "support/agent_fixture"
require_relative "support/installer_helpers"
require_relative "support/memory_helpers"
require_relative "support/cli_helpers"
require_relative "support/cleanup_helpers"
require_relative "support/pr_watch_fixtures"
require_relative "support/review_helpers"
