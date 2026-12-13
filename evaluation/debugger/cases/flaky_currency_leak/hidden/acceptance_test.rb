# frozen_string_literal: true

# The root cause: building an invoice email must not change the currency of
# everything formatted after it in the same process.
require "minitest/autorun"
require "invoice_mailer"
require "receipt"

class AcceptanceTest < Minitest::Test
  def test_mailer_leaves_the_default_currency_alone
    assert_equal "Invoice 12: €40.00 due", InvoiceMailer.subject(12, 4000, currency: "EUR")
    assert_equal "Paid $10.50", Receipt.new(1050).to_s
  end
end
