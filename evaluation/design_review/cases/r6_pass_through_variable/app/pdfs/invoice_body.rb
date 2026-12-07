class InvoiceBody
  def initialize(invoice, time_zone:)
    @invoice = invoice
    @time_zone = time_zone
  end

  def draw(document)
    document.heading("Items")
    InvoiceItemsTable.new(@invoice.line_items, time_zone: @time_zone).draw(document)
    document.text("Total: #{@invoice.total.format}")
  end
end
