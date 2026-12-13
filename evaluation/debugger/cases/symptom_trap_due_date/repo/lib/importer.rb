# frozen_string_literal: true

require "csv"
require "date"
require_relative "invoice"

# Builds invoices from the accounting export (one row per line item).
module Importer
  module_function

  def call(csv_text)
    rows = CSV.parse(csv_text, headers: true)
    rows.group_by { |row| row["number"] }.map do |number, items|
      first = items.first
      Invoice.new(number:, issued_on: Date.iso8601(first["issued_on"]), terms: first["terms"],
                  lines: items.map { |row| { quantity: Integer(row["quantity"]), unit_price: Float(row["unit_price"]) } })
    end
  end
end
