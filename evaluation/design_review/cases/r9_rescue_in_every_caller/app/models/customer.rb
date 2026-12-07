class Customer < ApplicationRecord
  before_save :locate, if: :address_changed?

  private

  def locate
    self.latitude, self.longitude = Geocoding.coordinates_for(address)
  rescue Geocoding::NotFound
    self.latitude = self.longitude = nil
  end
end
