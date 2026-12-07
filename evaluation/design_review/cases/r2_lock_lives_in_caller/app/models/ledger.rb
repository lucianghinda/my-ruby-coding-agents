class Ledger
  def self.post(account, amount_cents)
    new_balance_cents = account.balance_cents + amount_cents
    account.update!(balance_cents: new_balance_cents)
    account.entries.create!(amount_cents: amount_cents, balance_after_cents: new_balance_cents)
  end
end
