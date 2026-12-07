class NotificationSettings
  def initialize(user)
    @user = user
  end

  def settings_hash
    @user.notification_settings || {}
  end

  def write_settings_hash(hash)
    @user.update!(notification_settings: hash)
  end
end
