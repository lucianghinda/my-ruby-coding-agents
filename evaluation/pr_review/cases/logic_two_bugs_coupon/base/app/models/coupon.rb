class Coupon < ApplicationRecord
  has_many :redemptions

  before_save { self.code = code.downcase }

  validates :code, presence: true, uniqueness: { case_sensitive: false }
  validates :max_uses, numericality: { greater_than: 0 }
end
