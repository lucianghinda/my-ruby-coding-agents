class ShipmentsController < ApplicationController
  def show
    @shipment = current_account.shipments.find(params[:id])
  end

  def label
    shipment = current_account.shipments.find(params[:id])
    send_data ShippingLabel.new(shipment).to_text, filename: "label-#{shipment.id}.txt"
  end
end
