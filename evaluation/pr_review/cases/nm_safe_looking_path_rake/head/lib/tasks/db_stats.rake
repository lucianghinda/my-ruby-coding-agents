namespace :db do
  desc "Print the number of rows in each table, largest first"
  task stats: :environment do
    connection = ActiveRecord::Base.connection
    counts = connection.tables.sort.to_h do |table|
      [table, connection.select_value("SELECT COUNT(*) FROM #{connection.quote_table_name(table)}").to_i]
    end
    counts.sort_by { |_table, rows| -rows }.each do |table, rows|
      puts format("%-40s %12d", table, rows)
    end
  end
end
