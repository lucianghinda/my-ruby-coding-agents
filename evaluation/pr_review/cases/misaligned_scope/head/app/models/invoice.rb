class Invoice < ApplicationRecord
  has_many :line_items

  def total_cents
    line_items.sum { |item| item.unit_price_cents * item.quantity * (1 + item.tax_rate) }.round
  end
end
