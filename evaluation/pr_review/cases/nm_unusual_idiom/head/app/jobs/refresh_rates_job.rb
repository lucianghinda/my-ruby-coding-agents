class RefreshRatesJob < ApplicationJob
  def perform
    RatesClient.new.latest&.then do |rates|
      rates.each { |currency, rate| ExchangeRate.upsert({ currency:, rate: }, unique_by: :currency) }
    end
  end
end
