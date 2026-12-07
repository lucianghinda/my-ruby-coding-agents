module Billing
  # Applies an event to our subscriptions. Owns what each event type means for
  # billing. Unknown event types, and events for subscriptions we do not
  # track, are ignored.
  class ApplyEvent
    def call(event)
      subscription = Subscription.find_by(provider_id: event.subscription_id)
      return unless subscription

      case event.type
      when "invoice.paid" then subscription.renew!(through: event.period_ends_at)
      when "invoice.payment_failed" then subscription.mark_past_due!
      end
    end
  end
end
