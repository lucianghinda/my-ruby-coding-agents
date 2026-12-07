# JSON for the mobile app's order list.
class OrderSummary
  def initialize(order)
    @order = order
  end

  def as_json(*)
    {
      id: @order.id,
      number: @order.number,
      status: @order.payment_status,
      shipped: @order.shipped? || @order.delivered?,
      total_cents: @order.total_cents
    }
  end
end
