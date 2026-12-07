class User < ApplicationRecord
  has_secure_password

  # A confirmation link stops working after 2 days or once the email changes.
  generates_token_for :email_confirmation, expires_in: 2.days do
    email
  end

  def confirm_email!
    update!(email_confirmed_at: Time.current)
  end
end
