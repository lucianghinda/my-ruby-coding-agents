class InvoicePdf
  def initialize(invoice, time_zone:)
    @invoice = invoice
    @time_zone = time_zone
  end

  def render
    document = PdfDocument.new(title: @invoice.number)
    InvoiceHeader.new(@invoice).draw(document)
    InvoiceBody.new(@invoice, time_zone: @time_zone).draw(document)
    document.to_pdf
  end
end
