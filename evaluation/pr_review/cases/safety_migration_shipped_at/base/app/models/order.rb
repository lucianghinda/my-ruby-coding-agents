class Order < ApplicationRecord
  belongs_to :customer

  enum :status, { pending: 0, paid: 1, shipped: 2 }

  def ship!
    update!(status: :shipped)
  end
end
