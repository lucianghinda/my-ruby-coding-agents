require "test_helper"

class ProductTest < ActiveSupport::TestCase
  test "search finds products by part of the name" do
    assert_equal [products(:mug)], Product.search("mu").to_a
  end

  test "search returns the second page in name order" do
    page_two = Product.search("Desk lamp", page: 2).map(&:name)

    assert_equal ["Desk lamp 26", "Desk lamp 27", "Desk lamp 28", "Desk lamp 29", "Desk lamp 30",
                  "Desk lamp 31", "Desk lamp 32"], page_two
  end
end
