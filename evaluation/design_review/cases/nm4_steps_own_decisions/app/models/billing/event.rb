module Billing
  # One provider event. Owns the provider's JSON layout; the rest of the app
  # sees only these readers. Events that are not about a subscription have a
  # nil subscription_id and period_ends_at.
  Event = Data.define(:id, :type, :subscription_id, :period_ends_at) do
    def self.parse(payload)
      json = JSON.parse(payload)
      object = json.fetch("data").fetch("object")
      new(id: json.fetch("id"), type: json.fetch("type"),
          subscription_id: object["subscription"],
          period_ends_at: object["period_end"]&.then { |seconds| Time.zone.at(seconds) })
    end
  end
end
