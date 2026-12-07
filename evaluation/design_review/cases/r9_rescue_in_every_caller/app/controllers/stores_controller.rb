class StoresController < ApplicationController
  def create
    store = current_account.stores.new(params.require(:store).permit(:name, :address))
    begin
      store.latitude, store.longitude = Geocoding.coordinates_for(store.address)
    rescue Geocoding::NotFound
      store.latitude = store.longitude = nil
    end
    store.save!
    redirect_to store
  end
end
