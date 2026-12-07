class CheckoutsController < ApplicationController
  def create
    order = current_cart.order
    Checkout.new.complete!(order, params.require(:payment_method_id))
    redirect_to order_path(order)
  rescue Checkout::CardDeclined => declined
    flash.now[:alert] = declined.message
    render :new, status: :unprocessable_entity
  end
end
