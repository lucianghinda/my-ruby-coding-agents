class Invoice < ApplicationRecord
  belongs_to :account

  validates :due_on, presence: true

  # Unpaid and due before today.
  scope :overdue, -> { where(paid_at: nil).where(due_on: ...Date.current) }

  def paid?
    paid_at.present?
  end
end
