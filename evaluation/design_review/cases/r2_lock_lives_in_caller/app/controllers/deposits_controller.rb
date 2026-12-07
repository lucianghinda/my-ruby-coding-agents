class DepositsController < ApplicationController
  def create
    account = current_user.accounts.find(params[:account_id])
    Account.transaction do
      account.lock!
      Ledger.post(account, params.require(:amount_cents).to_i)
    end
    redirect_to account_path(account), notice: "Deposit recorded"
  end
end
