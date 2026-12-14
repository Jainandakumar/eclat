class ReportsController < ApplicationController
  PER_PAGE = 25
  REPORT_COLUMNS = {
    'vendor' => ['Vendor', 'buyers.name'],
    'team' => ['Team', 'teams.name'],
    'airway_bill' => ['Airway bill', 'couriers.airway_bill_number'],
    'delivery_date' => ['Delivery date', "COALESCE(DATE_FORMAT(couriers.delivery_date, '%d-%m-%Y'), 'Awaiting delivery')"],
    'description' => ['Description', 'items.description'],
    'samples' => ['No of samples', 'items.number_of_samples'],
    'comments' => ['Vendor comments', "COALESCE(NULLIF(items.buyer_comments, ''), 'Not commented')"]
  }.freeze

	before_action :get_items, only: :index

	def index
	end

	def download_report
		@items = items_scope
		respond_to do |format|
	    format.xlsx {render xlsx: 'download_report',filename: "Report.xlsx"}
	    format.html { render :index }
	  end	
	end

	private

	def get_items
		@page = [params.fetch(:page, 1).to_i, 1].max
		@filters = params.fetch(:filters, ActionController::Parameters.new).permit(*REPORT_COLUMNS.keys).to_h.transform_values { |value| value.to_s.strip }.reject { |_, value| value.blank? }
		@query = params[:query].to_s.strip
		@sort = REPORT_COLUMNS.key?(params[:sort]) ? params[:sort] : 'delivery_date'
		@direction = params[:direction] == 'asc' ? 'asc' : 'desc'
		@delivery_from = params[:delivery_from].to_s.strip
		@delivery_to = params[:delivery_to].to_s.strip
		@date_errors = []
		from_date = parse_delivery_date(@delivery_from, 'Delivery from')
		to_date = parse_delivery_date(@delivery_to, 'Delivery to')
		if from_date && to_date && from_date > to_date
			@date_errors << 'Delivery from must be on or before delivery to.'
		end
		scope = items_scope.left_joins(courier: [:buyer, :team])
		@filters.each do |key, value|
			scope = scope.where("#{REPORT_COLUMNS.fetch(key).last} LIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(value)}%")
		end
		if @query.present?
			pattern = "%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"
			conditions = REPORT_COLUMNS.values.map { |_, column| "#{column} LIKE ?" }.join(' OR ')
			scope = scope.where(conditions, *Array.new(REPORT_COLUMNS.size, pattern))
		end
		if @date_errors.any?
			scope = scope.none
		else
			scope = scope.where('couriers.delivery_date >= ?', from_date) if from_date
			scope = scope.where('couriers.delivery_date <= ?', to_date) if to_date
		end
		sort_column = @sort == 'delivery_date' ? 'couriers.delivery_date' : REPORT_COLUMNS.fetch(@sort).last
		items = scope.reorder(Arel.sql("#{sort_column} #{@direction}, items.id #{@direction}"))
		             .limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE).to_a
		@has_next_page = items.length > PER_PAGE
		@items = items.first(PER_PAGE)
	end

	def parse_delivery_date(value, label)
		return if value.blank?
		raise Date::Error unless value.match?(/\A\d{4}-\d{2}-\d{2}\z/)

		Date.iso8601(value)
	rescue Date::Error
		@date_errors << "#{label} must be a valid date."
		nil
	end

	def items_scope
		Item.sent(current_user).includes(courier: [:buyer, :team]).order(:created_at)
	end
end
