require "csv"

class CsvExport
  def initialize(records, columns:, col_sep:, quote_char:, row_sep:, write_headers:, encoding:)
    @records = records
    @columns = columns
    @col_sep = col_sep
    @quote_char = quote_char
    @row_sep = row_sep
    @write_headers = write_headers
    @encoding = encoding
  end

  def to_s
    options = { col_sep: @col_sep, quote_char: @quote_char, row_sep: @row_sep,
                headers: @columns, write_headers: @write_headers, encoding: @encoding }
    CSV.generate(**options) do |csv|
      @records.each { |record| csv << @columns.map { |column| record.public_send(column) } }
    end
  end
end
