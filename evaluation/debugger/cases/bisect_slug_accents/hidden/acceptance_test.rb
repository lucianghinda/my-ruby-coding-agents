# frozen_string_literal: true

# The root cause: every accent is removed, not only the reported ones.
require "minitest/autorun"
require "slug"

class AcceptanceTest < Minitest::Test
  def test_other_accents
    assert_equal "zlutoucky-kun-angstrom-sao-tome", Slug.for("Žluťoučký kůň, Ångström, São Tomé")
  end

  def test_text_fold_removes_marks
    assert_equal "Noel", Text.fold("Noël")
  end
end
