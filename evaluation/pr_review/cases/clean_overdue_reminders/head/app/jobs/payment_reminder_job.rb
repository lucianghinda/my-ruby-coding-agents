class PaymentReminderJob < ApplicationJob
  def perform
    Invoice.overdue.find_each do |invoice|
      InvoiceMailer.reminder(invoice).deliver_later
    end
  end
end
