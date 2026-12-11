# frozen_string_literal: true

# The reported symptom.
require "minitest/autorun"
require "slug"

class SymptomTest < Minitest::Test
  def test_reported_title
    assert_equal "creme-brulee", Slug.for("Crème brûlée")
  end
end
