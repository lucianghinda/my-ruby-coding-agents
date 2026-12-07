class SubscriptionService
  def initialize(gateway: BillingGateway.new)
    @gateway = gateway
  end

  def create_customer(email, name)
    @gateway.create_customer(email, name)
  end

  def create_subscription(customer_id, plan_id)
    @gateway.create_subscription(customer_id, plan_id)
  end

  def cancel_subscription(subscription_id)
    @gateway.cancel_subscription(subscription_id)
  end
end
