# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

# Someone who installs only the plugin has no agent_sessions gem. The script
# then says how to install it and exits non-zero. A shim on the load path
# stands in for the missing gem, so the test does not depend on what this
# machine has installed.
class MissingGemTest < Minitest::Test
  SCRIPT = File.expand_path('../scripts/session_digest.rb', __dir__)

  def test_without_the_gem_the_script_names_the_install_command
    Dir.mktmpdir('retro-week-shim') do |shim|
      File.write(File.join(shim, 'agent_sessions.rb'), "raise LoadError, 'cannot load such file -- agent_sessions'\n")
      _, err, status = Open3.capture3(ruby_env_cleared, RbConfig.ruby, '-I', shim, SCRIPT)

      assert_equal 1, status.exitstatus
      assert_includes err, 'gem install agent_sessions'
    end
  end

  def test_an_older_gem_gets_the_same_install_command
    Dir.mktmpdir('retro-week-shim') do |shim|
      File.write(File.join(shim, 'agent_sessions.rb'), "module Agent; module Sessions; VERSION = '0.4.1'; end; end\n")
      _, err, status = Open3.capture3(ruby_env_cleared, RbConfig.ruby, '-I', shim, SCRIPT)

      assert_equal 1, status.exitstatus
      assert_includes err, 'agent_sessions gem, 0.5.0 or newer. Install it with: gem install agent_sessions'
    end
  end

  private

  # The child Ruby must not load this process's bundle.
  def ruby_env_cleared
    ENV.keys.grep(/\A(BUNDLE_|BUNDLER_|GEM_|RUBYOPT\z|RUBYLIB\z)/).to_h { |key| [key, nil] }
  end
end
