class AddPerformanceIndexes < ActiveRecord::Migration[7.0]
  def change
    add_index :couriers, [:buyer_id, :courier_date] unless index_exists?(:couriers, [:buyer_id, :courier_date])
    add_index :couriers, [:buyer_id, :approved, :delivery_date], name: "index_couriers_on_buyer_approval_delivery" unless index_exists?(:couriers, [:buyer_id, :approved, :delivery_date], name: "index_couriers_on_buyer_approval_delivery")
    add_index :couriers, :team_id unless index_exists?(:couriers, :team_id)

    add_index :items, [:courier_id, :buyer_approved] unless index_exists?(:items, [:courier_id, :buyer_approved])
    add_index :items, [:courier_id, :sample_type_id] unless index_exists?(:items, [:courier_id, :sample_type_id])
    add_index :items, :sample_type_id unless index_exists?(:items, :sample_type_id)

    add_index :teams, :buyer_id unless index_exists?(:teams, :buyer_id)
    add_index :team_members, :team_id unless index_exists?(:team_members, :team_id)
  end
end
