require "test_helper"

class OrderTest < ActiveSupport::TestCase
  test "a paid order can be cancelled" do
    assert orders(:paid).cancellable?
  end

  test "an unpaid order cannot be cancelled" do
    assert_not orders(:unpaid).cancellable?
  end

  test "a shipped order cannot be cancelled" do
    assert_not orders(:shipped).cancellable?
  end
end
