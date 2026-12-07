class Order < ApplicationRecord
  belongs_to :customer
  has_many :line_items, dependent: :destroy

  enum :status, { pending: "pending", paid: "paid", shipped: "shipped", cancelled: "cancelled" }

  def total_cents
    line_items.sum(:total_cents)
  end

  def cancel_from_admin_dashboard!(admin)
    update!(status: :cancelled, cancelled_by: admin, cancel_reason: "Cancelled from the admin dashboard")
    OrderMailer.with(order: self).cancelled.deliver_later
    "Order ##{number} cancelled. #{customer.name} will get an email."
  end
end
