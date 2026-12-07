class ExportsController < ApplicationController
  def orders
    csv = CsvExport.new(current_account.orders, columns: %i[number placed_on total_cents],
                        col_sep: ",", quote_char: '"', row_sep: "\n", write_headers: true, encoding: "UTF-8").to_s
    send_data csv, filename: "orders.csv", type: "text/csv"
  end

  def customers
    csv = CsvExport.new(current_account.customers, columns: %i[email name],
                        col_sep: ",", quote_char: '"', row_sep: "\n", write_headers: true, encoding: "UTF-8").to_s
    send_data csv, filename: "customers.csv", type: "text/csv"
  end
end
