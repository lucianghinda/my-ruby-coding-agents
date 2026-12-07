class SubscriptionCharge < ApplicationRecord
  belongs_to :subscription

  def collect!
    charge = Retryable.call(on: [Stripe::StripeError]) do
      Stripe::Charge.create({ amount: amount_cents, currency: currency, customer: subscription.stripe_customer_id },
                            { idempotency_key: "subscription-charge-#{id}" })
    end
    update!(stripe_charge_id: charge.id, status: "collected")
  end
end
