class Checkout
  # Raised when the card issuer declines the charge. The message is safe to
  # show to the buyer.
  class CardDeclined < StandardError; end

  def complete!(order, payment_method_id)
    charge = PaymentGateway.charge(amount_cents: order.total_cents, currency: order.currency,
                                   payment_method: payment_method_id, idempotency_key: "order-#{order.id}")
    raise CardDeclined, charge.decline_message if charge.declined?

    order.update!(status: :paid, charge_id: charge.id)
  end
end
