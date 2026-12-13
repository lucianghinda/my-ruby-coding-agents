# frozen_string_literal: true

require "date"
require_relative "terms"

# An invoice with line items and payment terms.
class Invoice
  attr_reader :number, :issued_on, :terms, :lines

  def initialize(number:, issued_on:, terms:, lines:)
    @number = number
    @issued_on = issued_on
    @terms = terms
    @lines = lines
  end

  def total
    lines.sum { |line| line.fetch(:quantity) * line.fetch(:unit_price) }
  end

  def due_on
    days = Terms.days(terms)
    days && issued_on + days
  end
end
