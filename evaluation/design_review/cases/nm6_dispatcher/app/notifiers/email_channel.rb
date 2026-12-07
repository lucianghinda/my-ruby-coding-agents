class EmailChannel
  def deliver(notification)
    NotificationMailer.with(notification: notification).alert.deliver_later
  end
end
