class Store < ApplicationRecord
  def refresh_coordinates!
    place = Retryable.call(on: [Geocoder::Timeout]) { Geocoder.search(address).first }
    update!(latitude: place&.latitude, longitude: place&.longitude)
  end
end
