class LabelsController < ApplicationController
  def create
    parcel = current_shop.parcels.find(params[:parcel_id])
    postcode = params.require(:postcode)
    line = LabelLine.new.encode(postcode, weight_grams: parcel.weight_grams)
    send_data line, filename: "label-#{parcel.id}.txt"
  end
end
