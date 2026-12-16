# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "my_ruby_coding_agents"

require "minitest/autorun"

# Tests that need a notes folder set their own; the one in your shell must not leak in.
ENV.delete("NOTES_FOLDER")
require_relative "support/agent_fixture"
require_relative "support/installer_helpers"
require_relative "support/memory_helpers"
require_relative "support/cli_helpers"
require_relative "support/cleanup_helpers"
require_relative "support/pr_watch_fixtures"
require_relative "support/review_helpers"
