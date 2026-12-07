module Webhooks
  class BillingController < ActionController::API
    def create
      payload = request.raw_post
      signature = Billing::WebhookSignature.new(Rails.application.credentials.billing_webhook_secret)
      return head(:unauthorized) unless signature.valid?(payload, request.headers["Billing-Signature"])

      Billing::ApplyEvent.new.call(Billing::Event.parse(payload))
      head :ok
    end
  end
end
