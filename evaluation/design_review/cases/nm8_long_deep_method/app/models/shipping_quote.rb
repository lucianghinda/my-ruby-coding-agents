# Prices one parcel for one destination. Rates come from config/shipping_rates.yml.
class ShippingQuote
  VOLUMETRIC_DIVISOR = 5 # cm3 per gram, set by the carrier

  def initialize(rates)
    @rates = rates
  end

  # Returns the price in cents.
  def price_cents(parcel, destination)
    # Billable weight: the larger of actual and volumetric weight.
    volume_cm3 = parcel.length_cm * parcel.width_cm * parcel.height_cm
    billable_grams = [parcel.weight_grams, volume_cm3 / VOLUMETRIC_DIVISOR].max

    # Base price for the zone, by weight band.
    zone = @rates.zone_for(destination.country_code)
    # Bands are sorted by max_grams. Above the top band the carrier charges the top band price.
    band = zone.bands.find { |candidate| billable_grams <= candidate.max_grams } || zone.bands.last
    cents = band.price_cents

    # Fixed surcharges.
    cents += zone.remote_area_cents if destination.remote_area?
    longest_side_cm = [parcel.length_cm, parcel.width_cm, parcel.height_cm].max
    cents += zone.oversize_cents if longest_side_cm > zone.oversize_limit_cm
    cents += zone.signature_cents if parcel.signature_required?

    # Fuel surcharge: a percent of everything above, set monthly by the carrier.
    cents += (cents * @rates.fuel_surcharge_percent / 100.0).round

    # Carriers bill in whole tens of cents; round up.
    (cents / 10.0).ceil * 10
  end
end
