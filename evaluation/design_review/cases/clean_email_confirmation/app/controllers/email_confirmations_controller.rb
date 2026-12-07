class EmailConfirmationsController < ApplicationController
  allow_unauthenticated_access

  def show
    user = User.find_by_token_for(:email_confirmation, params[:token])
    if user
      user.confirm_email!
      redirect_to root_path, notice: "Email confirmed"
    else
      redirect_to new_session_path, alert: "That link has expired. Sign in to get a new one."
    end
  end
end
