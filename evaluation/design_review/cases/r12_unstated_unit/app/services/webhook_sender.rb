require "net/http"

class WebhookSender
  def initialize(endpoint, timeout: 5000)
    @endpoint = endpoint
    @timeout = timeout
  end

  def send_event(event)
    uri = URI(@endpoint.url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = @timeout
    http.read_timeout = @timeout
    request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    request.body = event.to_json
    http.request(request)
  end
end
