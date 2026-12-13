# frozen_string_literal: true

require "minitest/autorun"
require "slug"

class TestSlug < Minitest::Test
  def test_lowercases_and_dashes
    assert_equal "hello-world", Slug.for("Hello, World!")
  end
end
