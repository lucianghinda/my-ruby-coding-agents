class PurgeAbandonedCartsJob < ApplicationJob
  def perform
    Cart.where(user_id: nil).where(updated_at: ...30.days.ago).in_batches(of: 1_000) do |carts|
      CartItem.where(cart_id: carts.select(:id)).delete_all
      carts.delete_all
    end
  end
end
