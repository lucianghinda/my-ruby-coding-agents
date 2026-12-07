module Admin
  class OrdersController < Admin::BaseController
    def cancel
      order = Order.find(params[:id])
      message = order.cancel_from_admin_dashboard!(current_admin)
      redirect_to admin_order_path(order), notice: message
    end
  end
end
