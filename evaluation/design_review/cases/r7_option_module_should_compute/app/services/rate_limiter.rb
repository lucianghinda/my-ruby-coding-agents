# Fixed-window rate limit backed by Redis.
class RateLimiter
  def initialize(key, limit:, window_seconds:, redis_key_ttl_seconds:, redis: Redis.current)
    @key = key
    @limit = limit
    @window_seconds = window_seconds
    @redis_key_ttl_seconds = redis_key_ttl_seconds
    @redis = redis
  end

  def allow?
    window_key = "rate:#{@key}:#{Time.now.to_i / @window_seconds}"
    count = @redis.multi do |transaction|
      transaction.incr(window_key)
      transaction.expire(window_key, @redis_key_ttl_seconds)
    end.first
    count <= @limit
  end
end
