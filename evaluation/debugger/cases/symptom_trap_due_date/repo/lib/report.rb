# frozen_string_literal: true

# A plain-text summary of one invoice.
class Report
  def initialize(invoice)
    @invoice = invoice
  end

  def render
    [
      "Invoice #{@invoice.number}",
      "Total: #{format_money(@invoice.total)}",
      "Due: #{format_date(@invoice.due_on)}"
    ].join("\n")
  end

  private

  def format_money(amount)
    format("%.2f", amount)
  end

  def format_date(date)
    date.strftime("%Y-%m-%d")
  end
end
