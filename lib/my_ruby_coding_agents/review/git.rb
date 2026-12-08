# frozen_string_literal: true

require "open3"

module MyRubyCodingAgents
  module Review
    # A review step that cannot go on: a git or gh command failed, or the
    # bundle is not usable. The CLI prints the message and exits 1.
    class Error < StandardError; end

    # Runs read-only git and gh commands in the repository.
    class Git
      # Runs argv in dir. Returns [stdout, success], or nil when the
      # executable is not on PATH.
      RUNNER = lambda do |argv, dir|
        out, _err, status = Open3.capture3(*argv, chdir: dir)
        [out, status.success?]
      rescue Errno::ENOENT
        nil
      end

      attr_reader :root

      def initialize(root, runner: RUNNER)
        @root = root
        @runner = runner
      end

      # stdout of the command; raises Error when it fails.
      def run(*argv)
        out = try(*argv)
        return out if out

        raise Error, "`#{argv.join(" ")}` failed in #{root}"
      end

      # stdout of the command, or nil when it fails or is missing.
      def try(*argv)
        out, success = @runner.call(argv, root)
        out if success
      end
    end
  end
end
