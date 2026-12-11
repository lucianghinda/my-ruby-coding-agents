# frozen_string_literal: true

# The root cause: terms in any case give a due date.
require "minitest/autorun"
require "importer"
require "report"

class AcceptanceTest < Minitest::Test
  def test_imported_invoice_shows_its_due_date
    invoice = Importer.call("number,issued_on,terms,quantity,unit_price\nINV-7,2026-01-01,Net 30,2,60.00\n").first

    assert_includes Report.new(invoice).render, "Due: 2026-01-31"
  end

  def test_terms_ignore_case
    assert_equal 45, Terms.days("NET 45")
  end
end
