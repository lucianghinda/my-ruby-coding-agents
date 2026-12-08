class DormantAccountJob < ApplicationJob
  def perform
    User.find_each do |user|
      AccountMailer.come_back(user).deliver_later if user.dormant?
    end
  end
end
