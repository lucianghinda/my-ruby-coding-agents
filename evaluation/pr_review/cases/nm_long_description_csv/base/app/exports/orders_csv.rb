require "csv"

class OrdersCsv
  HEADERS = ["Number", "Date", "Total"].freeze

  def initialize(account)
    @account = account
  end

  def to_csv
    CSV.generate do |csv|
      csv << HEADERS
      @account.orders.order(:id).each do |order|
        csv << [order.number, order.created_at.to_date.iso8601, order.total.to_s]
      end
    end
  end
end
