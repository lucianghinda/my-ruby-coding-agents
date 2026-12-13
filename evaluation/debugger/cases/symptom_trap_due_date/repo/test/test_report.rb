# frozen_string_literal: true

require "minitest/autorun"
require "importer"
require "report"

class TestReport < Minitest::Test
  EXPORT = <<~CSV
    number,issued_on,terms,quantity,unit_price
    INV-7,2026-01-01,Net 30,2,60.00
  CSV

  def test_renders_a_manual_invoice
    invoice = Invoice.new(number: "INV-1", issued_on: Date.new(2026, 1, 1), terms: "net 14",
                          lines: [{ quantity: 1, unit_price: 99.5 }])

    assert_equal "Invoice INV-1\nTotal: 99.50\nDue: 2026-01-15", Report.new(invoice).render
  end

  def test_renders_an_imported_invoice
    invoice = Importer.call(EXPORT).first

    assert_includes Report.new(invoice).render, "Total: 120.00"
  end
end
