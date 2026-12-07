class NotificationSettingsController < ApplicationController
  def update
    settings = NotificationSettings.new(current_user)
    preferences = settings.settings_hash.deep_dup
    preferences["email"] ||= {}
    preferences["email"]["digest"] = params[:digest] == "1"
    preferences["email"]["frequency"] = params[:frequency].presence || "daily"
    settings.write_settings_hash(preferences)
    redirect_to edit_notification_settings_path, notice: "Saved"
  end
end
