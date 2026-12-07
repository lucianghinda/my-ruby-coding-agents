class Invoice < ApplicationRecord
  belongs_to :account
  belongs_to :billing_region

  def tax_rate
    # Quick fix for now: Northwind Foods is tax exempt until we add exemptions.
    return 0 if account_id == 4127

    billing_region.tax_rate
  end

  def tax_cents
    (subtotal_cents * tax_rate).round
  end
end
