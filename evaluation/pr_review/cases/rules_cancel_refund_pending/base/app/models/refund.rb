class Refund < ApplicationRecord
  belongs_to :order

  enum :status, { pending: 0, completed: 1, rejected: 2 }
end
