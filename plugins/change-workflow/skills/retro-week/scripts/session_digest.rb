#!/usr/bin/env ruby
# frozen_string_literal: true

# Prints a compact digest of each Claude Code and Codex session in a week, or
# of one session, through the agent_sessions gem. Run with --help for options.
$LOAD_PATH.unshift File.expand_path('lib', __dir__)
require 'session_digest/requirements'

problem = SessionDigest::Requirements.ruby_problem
if problem
  warn problem
  exit 1
end

require 'session_digest/cli'

exit SessionDigest::CLI.new(ARGV, out: $stdout, err: $stderr).run
