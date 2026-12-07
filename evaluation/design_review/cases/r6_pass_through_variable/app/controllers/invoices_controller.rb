class InvoicesController < ApplicationController
  def show
    invoice = current_account.invoices.find(params[:id])
    pdf = InvoicePdf.new(invoice, time_zone: current_user.time_zone).render
    send_data pdf, filename: "#{invoice.number}.pdf", type: "application/pdf"
  end
end
