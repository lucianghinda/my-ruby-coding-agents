class DeliveryZoneJob < ApplicationJob
  def perform(order)
    coordinates = begin
      Geocoding.coordinates_for(order.shipping_address)
    rescue Geocoding::NotFound
      nil
    end
    order.update!(delivery_zone: coordinates ? DeliveryZone.containing(*coordinates) : nil)
  end
end
