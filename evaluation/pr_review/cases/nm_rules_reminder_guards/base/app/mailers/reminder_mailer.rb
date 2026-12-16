class ReminderMailer < ApplicationMailer
  def reminder(subscription)
    @subscription = subscription
    mail to: subscription.customer.email, subject: "Your plan renews next week"
  end
end
