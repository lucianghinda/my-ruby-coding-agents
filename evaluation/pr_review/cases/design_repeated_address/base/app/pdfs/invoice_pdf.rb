class InvoicePdf
  def initialize(invoice)
    @invoice = invoice
  end

  def address_lines
    address = @invoice.billing_address
    lines = [address.name, address.company].compact_blank
    lines << address.street
    lines << address.street2 if address.street2.present?
    lines << [address.postal_code, address.city].join(" ")
    lines << address.region if address.region.present?
    lines << ISO3166::Country[address.country_code].common_name
    lines
  end
end
