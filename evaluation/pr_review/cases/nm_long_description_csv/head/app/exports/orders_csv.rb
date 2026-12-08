require "csv"

class OrdersCsv
  HEADERS = ["Number", "Date", "Total"].freeze
  # Excel in these locales reads a comma as the decimal mark, so it needs a semicolon between columns.
  SEMICOLON_LOCALES = %w[de fr it es nl].freeze

  def initialize(account)
    @account = account
  end

  def to_csv
    CSV.generate(col_sep: column_separator) do |csv|
      csv << HEADERS
      @account.orders.order(:id).each do |order|
        csv << [order.number, order.created_at.to_date.iso8601, order.total.to_s]
      end
    end
  end

  private

  def column_separator
    SEMICOLON_LOCALES.include?(@account.locale) ? ";" : ","
  end
end
