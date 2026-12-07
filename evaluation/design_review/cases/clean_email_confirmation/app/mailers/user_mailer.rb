class UserMailer < ApplicationMailer
  def email_confirmation
    @user = params[:user]
    @url = email_confirmation_url(token: @user.generate_token_for(:email_confirmation))
    mail to: @user.email, subject: "Confirm your email"
  end
end
