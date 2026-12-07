class InvoiceItemsTable
  def initialize(line_items, time_zone:)
    @line_items = line_items
    @time_zone = time_zone
  end

  def draw(document)
    document.table(%w[Date Description Amount]) do |table|
      @line_items.each do |item|
        table.row(item.delivered_at.in_time_zone(@time_zone).to_date.iso8601, item.description, item.amount.format)
      end
    end
  end
end
