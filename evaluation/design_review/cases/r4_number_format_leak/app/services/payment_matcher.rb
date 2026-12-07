class PaymentMatcher
  NUMBER_PATTERN = /INV-(\d{4})-(\d{5})/

  def initialize(account)
    @account = account
  end

  def invoice_for(bank_line)
    match_data = NUMBER_PATTERN.match(bank_line.reference)
    return unless match_data

    @account.invoices.find_by(number: "INV-#{match_data[1]}-#{match_data[2]}")
  end
end
