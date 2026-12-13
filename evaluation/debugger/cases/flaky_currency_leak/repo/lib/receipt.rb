# frozen_string_literal: true

require_relative "money_format"

# The line printed on a card payment receipt.
class Receipt
  def initialize(cents)
    @cents = cents
  end

  def to_s
    "Paid #{MoneyFormat.format(@cents)}"
  end
end
