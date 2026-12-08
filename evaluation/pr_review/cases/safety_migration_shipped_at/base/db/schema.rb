ActiveRecord::Schema[8.0].define(version: 2026_11_02_090000) do
  create_table "orders", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.integer "status", default: 0, null: false
    t.timestamps
  end
end
