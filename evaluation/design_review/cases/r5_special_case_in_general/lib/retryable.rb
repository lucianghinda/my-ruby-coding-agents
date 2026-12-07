# Runs the block and retries it with exponential backoff when it raises one of
# the given errors. Re-raises the last error after the final attempt.
module Retryable
  def self.call(attempts: 3, base_delay_seconds: 0.5, on: [StandardError])
    tries = 0
    begin
      tries += 1
      yield
    rescue *on => error
      raise if tries >= attempts
      raise if error.is_a?(Stripe::CardError) && error.code == "card_declined"

      sleep(base_delay_seconds * (2**(tries - 1)))
      retry
    end
  end
end
