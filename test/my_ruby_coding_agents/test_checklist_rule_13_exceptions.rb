# frozen_string_literal: true

require "test_helper"

# Rule 13 (check input where it enters) must never lead an agent to remove
# these checks. security-reviewer does not read the design checklist, so both
# texts hold the exceptions.
class TestChecklistRule13Exceptions < Minitest::Test
  ROOT = File.expand_path("../..", __dir__)
  REVIEWER = File.read(File.join(ROOT, "templates/agents/security-reviewer.md"))
  CHECKLIST = File.read(File.join(ROOT, "docs/design-checklist.md"))
  KEPT = ["model validation", "database constraint", "permission check", "crosses into another system"].freeze

  def test_security_reviewer_never_calls_them_redundant
    assert_names_all_kept REVIEWER[/Never recommend removing [^.]*\./]
  end

  def test_the_checklist_never_removes_them
    assert_names_all_kept CHECKLIST[/Never remove a [^.]*\./]
  end

  def test_security_reviewer_fixes_injection_where_the_value_is_used
    assert_match(/Injection, path and URL defects[^.]*primary fix is the safe API where the value is used/, REVIEWER)
  end

  private

  def assert_names_all_kept(sentence)
    KEPT.each { |check| assert_includes sentence.to_s, check }
  end
end
