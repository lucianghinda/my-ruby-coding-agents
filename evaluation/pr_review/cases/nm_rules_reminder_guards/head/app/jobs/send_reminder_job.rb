class SendReminderJob < ApplicationJob
  def perform(subscription)
    return unless subscription.active?
    return if subscription.reminder_sent_at?

    ReminderMailer.reminder(subscription).deliver_later
    subscription.update!(reminder_sent_at: Time.current)
  end
end
