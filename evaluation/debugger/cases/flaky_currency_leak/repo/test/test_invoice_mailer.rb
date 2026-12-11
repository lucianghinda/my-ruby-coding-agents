# frozen_string_literal: true

require "minitest/autorun"
require "invoice_mailer"

class TestInvoiceMailer < Minitest::Test
  def test_subject_in_the_customer_currency
    assert_equal "Invoice 12: €40.00 due", InvoiceMailer.subject(12, 4000, currency: "EUR")
  end
end
