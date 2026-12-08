require "json"
require "net/http"

class RatesClient
  class Error < StandardError; end

  URL = URI("https://rates.example.com/v1/latest")

  # nil when the provider has no rates yet (404), so callers keep the last known rates.
  def latest
    response = Net::HTTP.get_response(URL)
    case [response.code.to_i, response.body]
    in [200..299, String => body] then JSON.parse(body).fetch("rates")
    in [404, _] then nil
    in [status, _] then raise Error, "status #{status}"
    end
  end
end
