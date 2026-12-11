# frozen_string_literal: true

require "minitest/autorun"
require "money_format"

class TestMoneyFormat < Minitest::Test
  def test_dollars_by_default
    assert_equal "$0.99", MoneyFormat.format(99)
  end
end
