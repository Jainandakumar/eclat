class ItemsController < ApplicationController

	before_action :set_courier, except: [:send_reminder_mail]
	before_action :set_item, except: [:new, :create, :save_items, :delete_multiple_items, :edit_delivery_items, :update_delivery_items, :send_reminder_mail]

	def new
		@item = Item.new
		@sample_type_id = params[:sample_type_id]
		@courier_show_page = params[:courier_show_page]
	    respond_to do |format|
	      format.js {render file: "items/form.js.erb"}
	    end

	end

	def create
		@item = @courier.items.build(item_params.except(:courier_id))
		redirect_path = params[:courier_show_page].present? ? buyer_courier_path(@buyer, @courier) : sample_type_items_buyer_courier_path(@buyer, @courier, sample_type_id: @item.sample_type_id)
		respond_to do |format|
	      if @item.save
	        format.html { redirect_to redirect_path, notice: "Item was successfully added." }
	      else
	        format.html { render :new, status: :unprocessable_entity }
	        format.js
	      end
	    end
	end

	def edit
		@sample_type_id = params[:sample_type_id]
		@courier_show_page = params[:courier_show_page]
		respond_to do |format|
	      format.js
	    end
	end

	def update
		redirect_path = params[:courier_show_page].present? ? buyer_courier_path(@buyer, @courier) : sample_type_items_buyer_courier_path(@buyer, @courier, sample_type_id: @item.sample_type_id)
		respond_to do |format|
	      if @item.update(item_params)
	        format.html { redirect_to redirect_path, notice: "Item was successfully updated." }
	      else
	        format.html { render :edit, status: :unprocessable_entity }
	        format.js
	      end
	    end
	end

	def destroy
		sample_type_id = @item.sample_type_id
		Item.transaction do
			@item.destroy!
			@courier.items.where(sample_type_id: sample_type_id).order(:id).each_with_index do |item, index|
				item.update!(serial_number: index + 1)
			end
		end
		redirect_to buyer_courier_path(@buyer, @courier), notice: "Item was successfully deleted."
	end

	def save_items
		raw_items = params[:items].is_a?(ActionController::Parameters) ? params[:items] : ActionController::Parameters.new
		@sample_entry_values = {}
		@sample_entry_errors = {}
		1.upto(@courier.number_of_items) do |number|
			row = raw_items[number.to_s]
			row = ActionController::Parameters.new unless row.is_a?(ActionController::Parameters)
			@sample_entry_values[number.to_s] = row.permit(:sample_type_id, :description, :number_of_samples, :item_image).to_h
		end

		existing_items = @courier.items.where(serial_number: @sample_entry_values.keys).with_attached_item_image.order(:id).each_with_object({}) do |item, items|
			items[item.serial_number.to_s] ||= item
		end
		valid_type_ids = SampleType.where(id: @sample_entry_values.values.map { |row| row['sample_type_id'] }).pluck(:id).map(&:to_s)
		@sample_entry_values.each do |serial, row|
			errors = {}
			errors[:sample_type_id] = 'Select a valid sample type.' unless valid_type_ids.include?(row['sample_type_id'].to_s)
			errors[:description] = 'Enter a description.' if row['description'].to_s.strip.empty?
			quantity = row['number_of_samples'].to_s.strip
			if !quantity.match?(/\A[0-9]+\z/) || quantity.to_i < 1 || quantity.to_i > 2_147_483_647
				errors[:number_of_samples] = 'Enter a whole number of at least 1.'
			end
			image_error = if row['item_image'].blank? && !existing_items[serial]&.item_image&.attached?
				'Add a photo.'
			else
				SampleImageValidator.error_for(row['item_image'])
			end
			errors[:item_image] = image_error if image_error
			@sample_entry_errors[serial] = errors if errors.any?
		end

		if @sample_entry_errors.any?
			render_sample_entry_errors
			return
		end

		Item.transaction do
			@sample_entry_values.each do |serial_number, item_param|
				item = existing_items[serial_number] || @courier.items.build(serial_number: serial_number)
				item.assign_attributes(
					description: item_param['description'],
					sample_type_id: item_param['sample_type_id'],
					number_of_samples: item_param['number_of_samples']
				)
				item.item_image = item_param['item_image'] if item_param['item_image'].present?
				item.save!
			end
		end
		redirect_to buyer_courier_path(@buyer, @courier), notice: "Items were created successfully."
	rescue ActiveRecord::RecordInvalid => error
		serial = error.record.serial_number.to_s
		@sample_entry_errors[serial] ||= {}
		@sample_entry_errors[serial][:base] = error.record.errors.full_messages.to_sentence
		render_sample_entry_errors
	end

	def edit_delivery_items
		@items = @courier.items.includes(:sample_type).with_attached_item_image.order(Arel.sql("CAST(items.serial_number AS UNSIGNED) ASC"))
	end

	def update_delivery_items
		delivery_date = Date.new(params[:courier]['delivery_date(1i)'].to_i,params[:courier]['delivery_date(2i)'].to_i,params[:courier]['delivery_date(3i)'].to_i) rescue Date.today
		item_attributes = params.require(:items)
		item_ids = item_attributes.keys.map(&:to_i)
		unless @courier.items.where(id: item_ids).count == item_ids.uniq.length
			raise ActiveRecord::RecordNotFound, "One or more items are unavailable"
		end

		Item.transaction do
			@courier.update!(delivery_date: delivery_date)
			Item.upsert_all(item_attributes.each_pair.map do |id, item_param|
				{
					id: id.to_i,
					buyer_comments: item_param['buyer_comments'],
					received_status: true,
					updated_at: Time.current
				}
			end)
		end
		redirect_to buyer_courier_path(@buyer, @courier), notice: "Vendor comments were created successfully."
	end

	def delete_multiple_items
		@courier.items.where(sample_type_id: params[:sample_type_id]).destroy_all
		redirect_to buyer_courier_path(@buyer, @courier), notice: 'Sample type and items were successfully deleted.'
	end

	def send_reminder_mail
		if params[:from] == 'reports'
			send_all_items
			return_path = reports_path
		elsif params[:from] == 'pending_buyer_comments'
			send_all_items
			return_path = pending_comments_path
		else
			send_all_items(params[:id], params[:remarks])
			return_path = pending_buyer_comments_buyer_path(params[:id])
		end	
		respond_to do |format|
			format.html {redirect_to return_path, notice: 'Reminder mail successfully sent.'}
			format.json {render json: {status: 200, notice: 'Reminder mail successfully sent.'}}
		end
	end

	def send_all_items(buyer_id = nil, remarks = [])
		sent_couriers = if buyer_id.present?
			buyer = find_accessible_buyer(buyer_id)
			update_reminder_remarks!(buyer, remarks)
			buyer.couriers.where.not(delivery_date: nil)
		else
			Courier.delivered(current_user)
		end

		pending_items = Item.where(courier_id: sent_couriers.select(:id), buyer_approved: '')
		                    .includes(:sample_type, item_image_attachment: :blob, courier: [:buyer, :team])
		                    .order(Arel.sql("CAST(items.serial_number AS UNSIGNED) ASC"))

		pending_items.group_by { |item| item.courier.team }.each do |team, items|
			SendReminderMailer.send_mail(team, items).deliver_later
		end
	end

	private

	def render_sample_entry_errors
		@sample_types = SampleType.order(:name)
		@sample_items_by_serial = @courier.items.with_attached_item_image.order(:id).each_with_object({}) do |item, items|
			items[item.serial_number.to_s] ||= item
		end
		@sample_entry_has_uploads = @sample_entry_values.values.any? { |row| row['item_image'].present? }
		render 'couriers/sample_type_items', status: :unprocessable_entity
	end

	def item_params
		params.require(:item).permit(:serial_number, :description, :sample_type_id, :courier_id, :buyer_comments, :received_status, :number_of_samples, :item_image)
	end

	def set_courier
		@courier = find_accessible_courier(params[:courier_id])
		@buyer = @courier.buyer
	end

	def set_item
		@item = @courier.items.find(params[:id])
	end

	def update_reminder_remarks!(buyer, remarks)
		remark_values = if remarks.is_a?(ActionController::Parameters)
			remarks.to_unsafe_h
		elsif remarks.respond_to?(:to_h)
			remarks.to_h
		else
			{}
		end
		updates = remark_values.flat_map do |_index, values|
			values.to_h.map do |item_id, remark|
				{ id: item_id.to_i, remarks: remark, updated_at: Time.current }
			end
		end
		return if updates.empty?

		items_scope = Item.joins(:courier).where(couriers: { buyer_id: buyer.id })
		unless items_scope.where(id: updates.map { |update| update[:id] }).count == updates.length
			raise ActiveRecord::RecordNotFound, "One or more items are unavailable"
		end

		Item.transaction do
			updates.each do |update|
				items_scope.where(id: update[:id]).update_all(remarks: update[:remarks], updated_at: update[:updated_at])
			end
		end
	end
end
