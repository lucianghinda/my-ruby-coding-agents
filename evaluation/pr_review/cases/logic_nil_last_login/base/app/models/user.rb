class User < ApplicationRecord
  validates :email, presence: true

  # Set by SessionsController#create on every login; nil until the first one.
  def record_login!
    update!(last_login_at: Time.current)
  end
end
