class User < ApplicationRecord
  before_validation :normalize_email

  validates :email, presence: true, uniqueness: true
  validates :time_zone, inclusion: { in: ActiveSupport::TimeZone.all.map(&:name) }, allow_nil: true

  private

  def normalize_email
    self.email = email.to_s.strip.downcase.unicode_normalize(:nfkc)
  end
end
