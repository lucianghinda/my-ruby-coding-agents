class ReminderMailer < ApplicationMailer
  def trial_ending(subscription)
    @subscription = subscription
    mail to: subscription.customer.email, subject: "Your trial ends next week"
  end
end
