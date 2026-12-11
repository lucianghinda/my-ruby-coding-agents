# frozen_string_literal: true

require "minitest/autorun"
require "terms"

class TestTerms < Minitest::Test
  def test_net_days
    assert_equal 30, Terms.days("net 30")
  end

  def test_due_on_receipt
    assert_equal 0, Terms.days("Due on receipt")
  end

  def test_unknown_terms
    assert_nil Terms.days("whenever")
  end
end
