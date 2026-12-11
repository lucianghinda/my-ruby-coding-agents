# frozen_string_literal: true

# The reported symptom: the imported invoice's report renders.
require "minitest/autorun"
require "importer"
require "report"

class SymptomTest < Minitest::Test
  def test_imported_invoice_renders
    invoice = Importer.call("number,issued_on,terms,quantity,unit_price\nINV-7,2026-01-01,Net 30,2,60.00\n").first

    assert_includes Report.new(invoice).render, "Total: 120.00"
  end
end
