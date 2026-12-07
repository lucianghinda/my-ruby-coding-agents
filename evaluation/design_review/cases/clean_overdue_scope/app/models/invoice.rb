class Invoice < ApplicationRecord
  belongs_to :account

  enum :status, { draft: "draft", sent: "sent", paid: "paid", void: "void" }

  # Sent invoices whose due date has passed. Paid and void invoices are never overdue.
  scope :overdue, ->(today = Date.current) { sent.where(due_on: ...today) }

  def overdue?(today = Date.current)
    sent? && due_on < today
  end
end
