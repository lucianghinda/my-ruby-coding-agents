class Invoice < ApplicationRecord
  belongs_to :account

  validates :due_on, presence: true

  def paid?
    paid_at.present?
  end
end
