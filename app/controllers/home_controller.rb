require 'tmpdir'

class HomeController < ApplicationController
  def index
    @summary = HomePresenter.new(current_user).summary
  end

  def pending_comments
    @presenter = HomePresenter.new(current_user).pending_comments
  end

  def pending_approval
    @presenter = HomePresenter.new(current_user).pending_approval
  end

  def export_pending_approval
    items = HomePresenter.new(current_user).pending_approval.return_pba
    if params[:filtered] == '1'
      ids = params[:item_ids].to_s.split(',').select { |id| id.match?(/\A\d+\z/) }.map(&:to_i).uniq
      accessible_items = items.where(id: ids).index_by(&:id)
      @items = ids.filter_map { |id| accessible_items[id] }
    else
      @items = items
    end

    Dir.mktmpdir('pending-approval-images-') do |directory|
      @export_image_directory = directory
      render xlsx: 'pending_approval', filename: 'Pending approvals.xlsx', disposition: 'attachment'
    end
  end

  def approved_items
    @presenter = HomePresenter.new(current_user).approved_items
  end

end
