# Sends a notification through the channel the user picked for it.
class Notifier
  CHANNELS = { "email" => EmailChannel, "sms" => SmsChannel, "push" => PushChannel }.freeze

  def deliver(notification)
    CHANNELS.fetch(notification.channel).new.deliver(notification)
  end
end
