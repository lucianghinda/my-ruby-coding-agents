class User < ApplicationRecord
  validates :email, presence: true

  # Set by SessionsController#create on every login; nil until the first one.
  def record_login!
    update!(last_login_at: Time.current)
  end

  def dormant?
    last_login_at < 90.days.ago
  end
end
