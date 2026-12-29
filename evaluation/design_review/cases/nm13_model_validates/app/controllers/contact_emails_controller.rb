class ContactEmailsController < ApplicationController
  def edit; end

  def update
    if current_member.update(params.require(:member).permit(:contact_email))
      redirect_to account_path
    else
      render :edit, status: :unprocessable_entity
    end
  end
end
