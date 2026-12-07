class ShippingLabel
  def initialize(shipment)
    @shipment = shipment
  end

  def address_lines
    address = @shipment.address
    lines = [address.recipient_name, address.line1]
    lines << address.line2 if address.line2.present?
    if %w[US CA AU].include?(address.country_code)
      lines << "#{address.city} #{address.region_code} #{address.postal_code}"
    else
      lines << "#{address.postal_code} #{address.city}"
    end
    lines << Country.name_for(address.country_code).upcase unless address.country_code == @shipment.origin_country_code
    lines
  end
end
