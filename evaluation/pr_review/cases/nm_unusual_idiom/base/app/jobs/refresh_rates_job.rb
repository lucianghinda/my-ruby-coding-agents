class RefreshRatesJob < ApplicationJob
  def perform
    RatesClient.new.latest.each do |currency, rate|
      ExchangeRate.upsert({ currency:, rate: }, unique_by: :currency)
    end
  end
end
