# frozen_string_literal: true

require "minitest/autorun"
require "slug"

class TestSlug < Minitest::Test
  def test_lowercases_and_dashes
    assert_equal "hello-world", Slug.for("Hello, World!")
  end

  def test_collapses_spaces
    assert_equal "a-b", Slug.for("  a    b ")
  end

  def test_unique_appends_a_number
    assert_equal "hello-3", Slug.unique("Hello", %w[hello hello-2])
  end

  def test_max_length
    assert_equal "abcdefghij" * 6, Slug.for("abcdefghij" * 7)
  end

  def test_drops_apostrophes
    assert_equal "lucys-notes", Slug.for("Lucy's notes")
  end
end
