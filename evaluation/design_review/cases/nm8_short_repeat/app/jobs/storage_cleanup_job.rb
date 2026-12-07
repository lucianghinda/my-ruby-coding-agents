class StorageCleanupJob < ApplicationJob
  def perform(account)
    return unless account.active?

    account.uploads.orphaned.where(created_at: ...30.days.ago).find_each(&:purge_later)
  end
end
