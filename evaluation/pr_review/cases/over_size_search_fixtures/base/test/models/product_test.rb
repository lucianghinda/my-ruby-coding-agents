require "test_helper"

class ProductTest < ActiveSupport::TestCase
  test "search finds products by part of the name" do
    assert_equal [products(:mug)], Product.search("mu").to_a
  end
end
