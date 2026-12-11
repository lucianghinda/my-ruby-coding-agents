# frozen_string_literal: true

require "minitest/autorun"
require "receipt"

class TestReceipt < Minitest::Test
  def test_paid_line
    assert_equal "Paid $10.50", Receipt.new(1050).to_s
  end
end
