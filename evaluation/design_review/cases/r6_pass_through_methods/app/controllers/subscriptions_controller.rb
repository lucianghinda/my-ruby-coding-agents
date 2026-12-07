class SubscriptionsController < ApplicationController
  def create
    service = SubscriptionService.new
    customer_id = current_account.billing_customer_id ||
                  service.create_customer(current_account.billing_email, current_account.name)
    subscription_id = service.create_subscription(customer_id, params.require(:plan_id))
    current_account.update!(billing_customer_id: customer_id, billing_subscription_id: subscription_id)
    redirect_to billing_path
  end

  def destroy
    SubscriptionService.new.cancel_subscription(current_account.billing_subscription_id)
    current_account.update!(billing_subscription_id: nil)
    redirect_to billing_path
  end
end
