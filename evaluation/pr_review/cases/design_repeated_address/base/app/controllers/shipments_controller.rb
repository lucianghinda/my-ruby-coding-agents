class ShipmentsController < ApplicationController
  def show
    @shipment = current_account.shipments.find(params[:id])
  end
end
