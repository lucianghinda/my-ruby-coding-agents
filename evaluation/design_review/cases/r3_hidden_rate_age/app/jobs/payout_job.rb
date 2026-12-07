class PayoutJob < ApplicationJob
  def perform(payout)
    amount_cents = Currency.convert(payout.amount_cents, from: payout.currency, to: payout.bank_currency)
    Bank.transfer(payout.bank_account, amount_cents, payout.bank_currency, idempotency_key: "payout-#{payout.id}")
    payout.update!(sent_cents: amount_cents, status: "sent")
  end
end
