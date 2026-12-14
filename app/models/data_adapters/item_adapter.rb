module DataAdapters
  class ItemAdapter
    COMMENT_DECISIONS = { 'Approved' => 'Approved', 'Approve' => 'Approved', 'Pending' => 'Pending', 'Reject' => 'Pending' }.freeze

    def initialize(items_scope = Item.all)
      @items_scope = items_scope
    end

    def update_pending_buyer_comments(items)
      filtered = items.each_with_object({}) do |(item_id, attributes), selected|
        status = COMMENT_DECISIONS[attributes['buyer_approved']]
        selected[item_id] = attributes.merge('buyer_approved' => status) if status
      end
      return 'No items updated. Choose Approve or Reject for at least one item.' if filtered.empty?

      ids = filtered.map { |item_id, _| item_id.to_i }
      assert_all_items_are_in_scope!(ids)

      Item.transaction do
        filtered.each do |item_id, attributes|
          @items_scope.where(id: item_id.to_i).update_all(
            buyer_approved: attributes["buyer_approved"],
            remarks: attributes["remarks"],
            updated_at: Time.current
          )
        end
      end
      'Vendor Comments and remarks updated successfully.'
    end

    def update_pending_buyer_approval(items)
      ids = items.fetch(:id).keys.map(&:to_i)
      assert_all_items_are_in_scope!(ids)
      @items_scope.where(id: ids).update_all(buyer_approved: 'Approved', updated_at: Time.current)
    end

    def update_buyer_approved_items(items)
      ids = items.fetch(:id).keys.map(&:to_i)
      assert_all_items_are_in_scope!(ids)
      @items_scope.where(id: ids).update_all(buyer_approved: 'Pending', updated_at: Time.current)
    end

    private

    def assert_all_items_are_in_scope!(ids)
      return if @items_scope.where(id: ids).count == ids.uniq.length

      raise ActiveRecord::RecordNotFound, "One or more items are unavailable"
    end
  end

end
