require "test_helper"

class TrialReminderJobTest < ActiveJob::TestCase
  test "an active subscription gets one reminder and is marked as reminded" do
    subscription = subscriptions(:active)

    assert_enqueued_emails 1 do
      TrialReminderJob.perform_now(subscription)
    end
    assert subscription.reload.trial_reminder_sent_at?
  end

  test "running the job twice sends one reminder" do
    subscription = subscriptions(:active)

    assert_enqueued_emails 1 do
      2.times { TrialReminderJob.perform_now(subscription) }
    end
  end

  test "paused and cancelled subscriptions get no reminder and stay unmarked" do
    %i[paused cancelled].each do |name|
      assert_no_enqueued_emails { TrialReminderJob.perform_now(subscriptions(name)) }
      assert_nil subscriptions(name).reload.trial_reminder_sent_at
    end
  end

  test "an active subscription already reminded gets no second reminder" do
    assert_no_enqueued_emails { TrialReminderJob.perform_now(subscriptions(:reminded)) }
  end
end
