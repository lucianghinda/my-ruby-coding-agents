class Product < ApplicationRecord
  PER_PAGE = 25

  def self.search(term, page: 1)
    where("name LIKE ?", "%#{sanitize_sql_like(term)}%")
      .order(:name, :id)
      .limit(PER_PAGE)
      .offset((page - 1) * PER_PAGE)
  end
end
