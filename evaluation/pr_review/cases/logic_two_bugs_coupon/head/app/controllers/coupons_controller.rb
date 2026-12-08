class CouponsController < ApplicationController
  def show
    @coupon = Coupon.find(params[:id])
  end

  def redeem
    coupon = Coupon.find_by!(code: params[:code].to_s.strip.upcase)
    coupon.redeem!(current_order)
    redirect_to checkout_path, notice: "Coupon applied"
  rescue ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid
    redirect_to checkout_path, alert: "This coupon cannot be used"
  end
end
