ActiveRecord::Schema[8.0].define(version: 2026_12_05_100000) do
  create_table "orders", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "shipped_at"
    t.timestamps
  end
end
