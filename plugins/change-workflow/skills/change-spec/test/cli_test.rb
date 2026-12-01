# frozen_string_literal: true

require_relative 'test_helper'
require 'tmpdir'

class CliTest < Minitest::Test
  include ChangeSpecTestHelpers

  SCRIPT = File.expand_path('../scripts/spec_check.rb', __dir__)

  def run_check(text, *args)
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'spec.md')
      File.write(path, text)
      output = IO.popen(['ruby', SCRIPT, path, *args], err: %i[child out], &:read)
      [output, $?.exitstatus]
    end
  end

  def test_a_clean_document_exits_zero_and_prints_the_counts
    output, status = run_check(valid_spec)

    assert_equal 0, status, output
    assert_match(/no errors/, output)
    assert_match(%r{prose 515/1200 words}, output)
    assert_match(/requirements 1/, output)
    assert_match(/pieces 2/, output)
  end

  def test_a_broken_document_exits_one_and_names_the_line
    output, status = run_check(replace_once(valid_spec, '| 2 | yes | no | Allow the post. | R1 |',
                                           '| 2 | yes |  | Allow the post. | R1 |'))

    assert_equal 1, status
    assert_match(/ERRORS \(1\)/, output)
    assert_match(/^\s+L\d+\s+empty-cell/, output)
  end

  def test_errors_only_hides_the_warnings
    text = replace_once(valid_spec, '## Appendix — evidence', '## Notes')
    with_warnings, = run_check(text)
    without, = run_check(text, '--errors-only')

    assert_match(/WARNINGS/, with_warnings)
    refute_match(/WARNINGS/, without)
  end

  def test_the_budgets_can_be_overridden
    _, status = run_check(valid_spec, '--prose-budget', '10')

    assert_equal 1, status
  end

  def test_a_missing_file_exits_two
    output = IO.popen(['ruby', SCRIPT, '/no/such/spec.md'], err: %i[child out], &:read)

    assert_equal 2, $?.exitstatus
    assert_match(/no such file/, output)
  end

  def test_no_argument_exits_two_with_the_usage_line
    output = IO.popen(['ruby', SCRIPT], err: %i[child out], &:read)

    assert_equal 2, $?.exitstatus
    assert_match(/Usage: ruby spec_check.rb/, output)
  end

  def test_help_exits_zero
    output = IO.popen(['ruby', SCRIPT, '--help'], err: %i[child out], &:read)

    assert_equal 0, $?.exitstatus
    assert_match(/--prose-budget/, output)
    assert_match(/Exit status/, output)
  end
end
