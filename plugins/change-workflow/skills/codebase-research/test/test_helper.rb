# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../scripts/lib', __dir__)

require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'

module CodebaseResearchTestHelpers
  def git!(repo, *args)
    out = IO.popen(['git', '-C', repo, *args], err: %i[child out], &:read)
    raise "git #{args.join(' ')} failed: #{out}" unless $?.success?

    out
  end

  # A small repo with real files at known line numbers, so a citation can be
  # resolved and a wrong one can be shown to fail.
  def with_repo(files: nil)
    files ||= {
      'app/models/subscription.rb' => (1..12).map { |i| "  # subscription line #{i}\n" }.join,
      'app/services/billing/renew_subscription.rb' => "module Billing\n  class RenewSubscription\n    def call\n      true\n    end\n  end\nend\n",
      'docs/index.md' => "# docs\n"
    }
    Dir.mktmpdir do |dir|
      repo = File.join(dir, 'repo')
      files.each do |path, content|
        full = File.join(repo, path)
        FileUtils.mkdir_p(File.dirname(full))
        File.write(full, content)
      end
      git!(repo, 'init', '-q', '-b', 'main')
      git!(repo, 'config', 'user.email', 'test@anthropic.com')
      git!(repo, 'config', 'user.name', 'Test')
      # `git commit` starts `git maintenance run --auto --detach`; that process still
      # holds .git/objects/maintenance.lock when mktmpdir deletes the repo.
      git!(repo, 'config', 'maintenance.auto', 'false')
      git!(repo, 'add', '-A')
      git!(repo, 'commit', '-qm', 'initial')
      # realpath because the class resolves it too: on macOS /var is a symlink to
      # /private/var, and comparing one against the other is the same mistake as
      # loading a skill package through its symlink instead of its real directory.
      yield File.realpath(repo), File.realpath(dir)
    end
  end
end
