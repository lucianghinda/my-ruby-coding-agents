require "csv"

module Contacts
  class Reader
    def initialize(path)
      @path = path
    end

    def rows
      CSV.read(@path, col_sep: ";", encoding: "bom|utf-8").drop(1)
    end
  end
end
