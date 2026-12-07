class Currency
  RATE_CACHE_TTL = 24.hours

  def self.convert(amount_cents, from:, to:)
    return amount_cents if from == to

    rate = Rails.cache.fetch("fx/#{from}/#{to}", expires_in: RATE_CACHE_TTL) do
      FxProvider.rate(from, to)
    end
    (amount_cents * rate).round
  end
end
