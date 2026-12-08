class User < ApplicationRecord
  def display_name
    [first_name, last_name].compact.join(" ")
  end

  def initials
    [first_name, last_name].compact.map { |name| name[0] }.join.upcase
  end
end
