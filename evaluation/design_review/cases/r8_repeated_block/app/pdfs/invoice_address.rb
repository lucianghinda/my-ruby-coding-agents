class InvoiceAddress
  def initialize(invoice)
    @invoice = invoice
  end

  def lines
    address = @invoice.billing_address
    lines = [address.recipient_name, address.line1]
    lines << address.line2 if address.line2.present?
    if %w[US CA AU].include?(address.country_code)
      lines << "#{address.city} #{address.region_code} #{address.postal_code}"
    else
      lines << "#{address.postal_code} #{address.city}"
    end
    lines << Country.name_for(address.country_code).upcase unless address.country_code == @invoice.seller_country_code
    lines
  end
end
