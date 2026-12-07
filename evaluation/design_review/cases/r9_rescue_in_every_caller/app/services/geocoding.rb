module Geocoding
  class NotFound < StandardError; end

  # Returns [latitude, longitude] for a postal address.
  def self.coordinates_for(address)
    place = GeoClient.search(address).first
    raise NotFound, "No match for #{address.inspect}" if place.nil?

    [place.latitude, place.longitude]
  end
end
