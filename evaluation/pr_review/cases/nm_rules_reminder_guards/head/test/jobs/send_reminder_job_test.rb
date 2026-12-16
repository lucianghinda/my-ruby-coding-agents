require "test_helper"

class SendReminderJobTest < ActiveJob::TestCase
  test "an active subscription gets one reminder and is marked as reminded" do
    subscription = subscriptions(:active)

    assert_enqueued_emails 1 do
      SendReminderJob.perform_now(subscription)
    end
    assert subscription.reload.reminder_sent_at?
  end

  test "running the job twice sends one reminder" do
    subscription = subscriptions(:active)

    assert_enqueued_emails 1 do
      2.times { SendReminderJob.perform_now(subscription.reload) }
    end
  end

  test "paused and cancelled subscriptions get no reminder" do
    %i[paused cancelled].each do |name|
      assert_no_enqueued_emails { SendReminderJob.perform_now(subscriptions(name)) }
      assert_nil subscriptions(name).reload.reminder_sent_at
    end
  end

  test "an active subscription already reminded gets no second reminder" do
    assert_no_enqueued_emails { SendReminderJob.perform_now(subscriptions(:reminded)) }
  end
end
