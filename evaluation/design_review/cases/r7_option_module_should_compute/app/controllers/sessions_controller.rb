class SessionsController < ApplicationController
  def create
    limiter = RateLimiter.new("login:#{request.remote_ip}", limit: 5, window_seconds: 60, redis_key_ttl_seconds: 60)
    return head(:too_many_requests) unless limiter.allow?

    user = User.authenticate_by(email: params[:email], password: params[:password])
    if user
      start_session(user)
      redirect_to root_path
    else
      flash.now[:alert] = "Wrong email or password"
      render :new, status: :unprocessable_entity
    end
  end
end
