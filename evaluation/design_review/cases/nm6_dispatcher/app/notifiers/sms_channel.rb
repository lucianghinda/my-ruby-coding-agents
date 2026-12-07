class SmsChannel
  MAX_LENGTH = 160

  def deliver(notification)
    phone = notification.user.phone_number
    return if phone.blank?

    SmsClient.new.send_message(to: phone, body: notification.body.truncate(MAX_LENGTH))
  end
end
