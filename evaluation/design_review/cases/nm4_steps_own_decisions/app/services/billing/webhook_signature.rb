module Billing
  # Checks the provider's HMAC signature header. Owns the signing scheme and the
  # five-minute replay window.
  class WebhookSignature
    TOLERANCE_SECONDS = 300

    def initialize(secret)
      @secret = secret
    end

    def valid?(payload, header, now: Time.current)
      timestamp, signature = header.to_s.split(",", 2)
      return false if timestamp.blank? || signature.blank?
      return false if (now.to_i - timestamp.to_i).abs > TOLERANCE_SECONDS

      expected = OpenSSL::HMAC.hexdigest("SHA256", @secret, "#{timestamp}.#{payload}")
      ActiveSupport::SecurityUtils.secure_compare(expected, signature)
    end
  end
end
