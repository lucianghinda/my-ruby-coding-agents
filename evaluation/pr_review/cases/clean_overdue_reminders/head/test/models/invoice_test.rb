require "test_helper"

class InvoiceTest < ActiveSupport::TestCase
  test "overdue lists unpaid invoices due before today" do
    account = accounts(:acme)
    late = Invoice.create!(account:, due_on: Date.current - 1)
    Invoice.create!(account:, due_on: Date.current)
    Invoice.create!(account:, due_on: Date.current - 1, paid_at: Time.current)

    assert_equal [late], Invoice.overdue.to_a
  end
end
