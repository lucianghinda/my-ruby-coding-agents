# frozen_string_literal: true

require "stringio"
require "tmpdir"

# Runs the CLI with captured output for CLI tests.
module CLIHelpers
  # Stands in for the real `claude` and `codex` programs, which no test may
  # run: every plugin command succeeds and prints nothing.
  FAKE_PLUGIN_RUNNER = ->(_argv, _dir) { ["", true] }

  # Returns the exit code, stdout text, and stderr text.
  def run_cli(*argv, plugin_runner: FAKE_PLUGIN_RUNNER)
    out = StringIO.new
    err = StringIO.new
    code = MyRubyCodingAgents::CLI.run(argv, out:, err:, plugin_runner:)
    [code, out.string, err.string]
  end
end
