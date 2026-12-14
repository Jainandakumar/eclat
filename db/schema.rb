# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_11_16_000000) do
  create_table "active_storage_attachments", charset: "utf8mb3", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", charset: "utf8mb3", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", precision: nil, null: false
    t.string "service_name"
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", charset: "utf8mb3", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "buyers", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "name"
    t.text "address"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "company", default: "Eclat International"
    t.string "email", default: "merch@banumathiexports.com"
  end

  create_table "couriers", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "airway_bill_number"
    t.text "buyer_comments"
    t.integer "buyer_id"
    t.date "courier_date"
    t.text "description"
    t.boolean "received_status", default: false
    t.integer "team_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "approved", default: false
    t.date "delivery_date"
    t.integer "number_of_items", default: 0
    t.index ["buyer_id", "approved", "delivery_date"], name: "index_couriers_on_buyer_approval_delivery"
    t.index ["buyer_id", "courier_date"], name: "index_couriers_on_buyer_id_and_courier_date"
    t.index ["team_id"], name: "index_couriers_on_team_id"
  end

  create_table "items", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "serial_number"
    t.text "description"
    t.integer "sample_type_id"
    t.integer "courier_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "received_status", default: false
    t.text "buyer_comments"
    t.integer "number_of_samples", default: 0
    t.string "buyer_approved", default: ""
    t.text "remarks"
    t.index ["courier_id", "buyer_approved"], name: "index_items_on_courier_id_and_buyer_approved"
    t.index ["courier_id", "sample_type_id"], name: "index_items_on_courier_id_and_sample_type_id"
    t.index ["sample_type_id"], name: "index_items_on_sample_type_id"
  end

  create_table "sample_types", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "team_members", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "phone"
    t.integer "team_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["team_id"], name: "index_team_members_on_team_id"
  end

  create_table "teams", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "name"
    t.integer "buyer_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["buyer_id"], name: "index_teams_on_buyer_id"
  end

  create_table "users", id: :integer, charset: "utf8mb3", force: :cascade do |t|
    t.string "name"
    t.string "phone"
    t.boolean "is_active"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.boolean "is_admin", default: false
    t.string "role"
    t.text "buyer_ids"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
end
