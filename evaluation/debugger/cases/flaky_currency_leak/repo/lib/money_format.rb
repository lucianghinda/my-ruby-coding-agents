# frozen_string_literal: true

# Formats amounts in cents for people to read.
module MoneyFormat
  SYMBOLS = { "USD" => "$", "EUR" => "€", "GBP" => "£" }.freeze

  class << self
    attr_writer :currency

    def currency
      @currency || "USD"
    end

    def format(cents)
      "#{SYMBOLS.fetch(currency)}#{Kernel.format("%.2f", cents / 100.0)}"
    end
  end
end
