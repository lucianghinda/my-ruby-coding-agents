class Member < ApplicationRecord
  # A unique index on contact_email covers two requests at the same moment.
  validates :contact_email, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
end
