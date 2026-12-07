class Invoice < ApplicationRecord
  belongs_to :account

  before_create :assign_number

  private

  def assign_number
    self.number = format("INV-%<year>d-%<sequence>05d", year: issued_on.year, sequence: account.next_invoice_sequence!)
  end
end
