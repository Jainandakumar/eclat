class HomePresenter
  attr_reader :return_pbc, :return_bai, :return_pba

  def initialize(current_user)
    @current_user = current_user
  end

  def summary
    courier_counts = Courier.where(buyer_id: @current_user.buyer_ids).pick(
      Arel.sql("COUNT(CASE WHEN courier_date IS NOT NULL THEN 1 END)"),
      Arel.sql("COUNT(CASE WHEN approved = TRUE AND delivery_date IS NULL THEN 1 END)"),
      Arel.sql("COUNT(CASE WHEN delivery_date IS NOT NULL THEN 1 END)")
    ) || [0, 0, 0]

    item_counts = Item.joins(:courier).where(couriers: { buyer_id: @current_user.buyer_ids }).pick(
      Arel.sql("COUNT(*)"),
      Arel.sql("COUNT(CASE WHEN couriers.delivery_date IS NOT NULL THEN 1 END)"),
      Arel.sql("COUNT(CASE WHEN items.buyer_approved = '' AND couriers.delivery_date IS NOT NULL THEN 1 END)"),
      Arel.sql("COUNT(CASE WHEN items.buyer_approved = 'Pending' THEN 1 END)"),
      Arel.sql("COUNT(CASE WHEN items.buyer_approved = 'Approved' THEN 1 END)")
    ) || [0, 0, 0, 0, 0]

    {
      couriers_sent: courier_counts[0],
      couriers_in_transit: courier_counts[1],
      couriers_delivered: courier_counts[2],
      items_sent: item_counts[0],
      items_delivered: item_counts[1],
      pending_comments: item_counts[2],
      pending_approval: item_counts[3],
      approved_items: item_counts[4]
    }
  end

  def pending_comments
    @return_pbc = build_courier_wise_data(Item.pending_buyer_comments(@current_user), '')
    self
  end

  def approved_items
    @return_bai = build_courier_data(Item.approved(@current_user), 'Approved')
    self
  end

  def pending_approval
    @return_pba = Item.pending(@current_user)
                      .joins(:courier)
                      .includes(courier: [:buyer, :team])
                      .with_attached_item_image
                      .order('couriers.delivery_date DESC', 'items.id DESC')
    self
  end

  private

  def build_courier_data(items_scope, approval_status)
    items_scope.joins(courier: [:buyer, :team])
               .select(<<~SQL.squish)
                 couriers.id AS grouped_courier_id,
                 couriers.buyer_id AS grouped_buyer_id,
                 buyers.name AS grouped_buyer_name,
                 couriers.airway_bill_number AS grouped_airway_bill_number,
                 teams.name AS grouped_team_name,
                 couriers.delivery_date AS grouped_delivery_date,
                 COUNT(items.id) AS grouped_item_count
               SQL
               .group("couriers.id", "couriers.buyer_id", "buyers.name", "couriers.airway_bill_number", "teams.name", "couriers.delivery_date")
               .order("couriers.delivery_date DESC")
               .map do |row|
      {
        id: row.read_attribute("grouped_courier_id"),
        buyer_id: row.read_attribute("grouped_buyer_id"),
        buyer_name: row.read_attribute("grouped_buyer_name"),
        airway_bill_number: row.read_attribute("grouped_airway_bill_number"),
        team: row.read_attribute("grouped_team_name"),
        no_of_items: row.read_attribute("grouped_item_count"),
        delivery_date: row.read_attribute("grouped_delivery_date")
      }
    end
  end

  def build_courier_wise_data(items_scope, _approval_status)
    items_scope.joins(courier: :buyer)
               .group("buyers.id", "buyers.name")
               .order("buyers.name")
               .pluck(
                 "buyers.id",
                 "buyers.name",
                 Arel.sql("COUNT(DISTINCT couriers.id)"),
                 Arel.sql("COUNT(items.id)")
               ).map do |buyer_id, buyer_name, courier_count, item_count|
      {
        buyer_id: buyer_id,
        buyer_name: buyer_name,
        no_of_couriers: courier_count,
        no_of_samples: item_count
      }
    end
  end
end
