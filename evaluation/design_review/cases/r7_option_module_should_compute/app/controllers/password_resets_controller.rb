class PasswordResetsController < ApplicationController
  def create
    limiter = RateLimiter.new("reset:#{request.remote_ip}", limit: 3, window_seconds: 3600,
                                                            redis_key_ttl_seconds: 3600)
    return head(:too_many_requests) unless limiter.allow?

    PasswordResetMailer.with(email: params[:email]).reset.deliver_later
    redirect_to new_session_path, notice: "If that email exists, a reset link is on its way"
  end
end
