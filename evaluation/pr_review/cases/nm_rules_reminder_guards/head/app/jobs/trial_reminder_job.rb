class TrialReminderJob < ApplicationJob
  def perform(subscription)
    return unless subscription.active?

    claimed = Subscription.where(id: subscription.id, trial_reminder_sent_at: nil)
                          .update_all(trial_reminder_sent_at: Time.current)
    ReminderMailer.trial_ending(subscription).deliver_later if claimed == 1
  end
end
