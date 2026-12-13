# frozen_string_literal: true

require_relative "money_format"

# Builds the invoice email for a customer who pays in their own currency.
module InvoiceMailer
  module_function

  def subject(number, cents, currency:)
    MoneyFormat.currency = currency
    "Invoice #{number}: #{MoneyFormat.format(cents)} due"
  end
end
