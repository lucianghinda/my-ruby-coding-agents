ActiveRecord::Schema[8.0].define(version: 2026_10_01_120000) do
  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.datetime "last_login_at"
    t.timestamps
  end
end
