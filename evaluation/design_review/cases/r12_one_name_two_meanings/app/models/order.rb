class Order < ApplicationRecord
  # Fulfilment state of the order.
  enum :status, { pending: "pending", packed: "packed", shipped: "shipped", delivered: "delivered" }

  # State of the payment for the order.
  enum :payment_status, { unpaid: "unpaid", paid: "paid", refunded: "refunded" }, prefix: :payment
end
