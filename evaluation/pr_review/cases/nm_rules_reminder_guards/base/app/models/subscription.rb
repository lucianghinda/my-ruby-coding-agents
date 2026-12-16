class Subscription < ApplicationRecord
  belongs_to :customer

  enum :status, { active: 0, paused: 1, cancelled: 2 }
end
