# frozen_string_literal: true

# Payment terms such as "net 30" or "due on receipt".
module Terms
  NET = /\Anet (\d+)\z/
  ON_RECEIPT = "due on receipt"

  module_function

  # Days until payment is due, or nil when the terms are not understood.
  def days(text)
    text = text.to_s.strip
    return 0 if text.casecmp?(ON_RECEIPT)

    match = NET.match(text)
    match && Integer(match[1])
  end
end
