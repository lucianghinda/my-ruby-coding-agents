class OverdueInvoicesController < ApplicationController
  def index
    @invoices = current_account.invoices.overdue.order(:due_on, :id)
  end
end
