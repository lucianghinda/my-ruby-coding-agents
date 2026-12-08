class Coupon < ApplicationRecord
  has_many :redemptions

  before_save { self.code = code.downcase }

  validates :code, presence: true, uniqueness: { case_sensitive: false }
  validates :max_uses, numericality: { greater_than: 0 }

  def redeemable?
    redemptions.count <= max_uses
  end

  def redeem!(order)
    raise ActiveRecord::RecordInvalid, self unless redeemable?

    redemptions.create!(order:)
  end
end
