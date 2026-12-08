require "json"
require "net/http"

class RatesClient
  class Error < StandardError; end

  URL = URI("https://rates.example.com/v1/latest")

  def latest
    response = Net::HTTP.get_response(URL)
    raise Error, "status #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body).fetch("rates")
  end
end
