class PaymentReminderJob < ApplicationJob
  def perform
    Invoice.where(paid_at: nil).find_each do |invoice|
      InvoiceMailer.reminder(invoice).deliver_later
    end
  end
end
