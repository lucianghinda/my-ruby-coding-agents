module Contacts
  class Transformer
    def call(rows)
      rows.map do |row|
        { email: row[0].to_s.strip.downcase, name: row[1], phone: row[3] }
      end
    end
  end
end
