class Order < ApplicationRecord
  belongs_to :customer
  has_many :refunds

  def paid? = paid_at.present?
  def shipped? = shipped_at.present?
  def refund_pending? = refunds.pending.exists?

  def cancellable?
    paid? && !shipped? && !refund_pending?
  end
end
