class PushChannel
  def deliver(notification)
    notification.user.devices.active.find_each do |device|
      PushClient.new.push(token: device.token, title: notification.title, body: notification.body)
    end
  end
end
