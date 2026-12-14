class CouriersController < ApplicationController

	before_action :set_buyer, except: [:all_couriers, :new_courier, :save_courier, :undelivered_couriers, :update_courier_delivery_dates]
	before_action :set_courier, except: [:index, :new, :create, :all_couriers, :new_courier, :save_courier, :undelivered_couriers, :update_courier_delivery_dates]

	def index
		@couriers = @buyer.couriers.order(:courier_date).includes(:team, :items)
		respond_to do |format|
  		format.js {render file: "couriers/index.js.erb"}
  		format.html{}
  	end
	end

	def new
		@courier = Courier.new
		@buyer_id = params[:buyer_id]
		@buyers = current_user.buyers
	end

	def create
		@buyers = accessible_buyers.order(:name)
		@courier = @buyer.couriers.build(courier_params.except(:buyer_id))
		if @courier.save
			redirect_to sample_type_items_buyer_courier_path(@buyer, @courier), notice: "Courier was successfully created."
		else
			render :new, status: :unprocessable_entity
		end
	end

	def edit
    respond_to do |format|
      format.js
    end
  end

  def update
    respond_to do |format|
      if @courier.update(courier_params)
        format.html { redirect_to buyer_couriers_path(@buyer), notice: "Courier was successfully updated." }
        format.js { flash[:notice] = "Courier was successfully updated."; render js: 'window.location.reload();' }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.js
      end
    end
  end

	def show
		@presenter = CourierPresenter.new(@courier).gather_data
		respond_to do |format|
	      format.js {render file: "items/index.js.erb"}
	      format.html
	    end
	end

	def sample_type_items
		@sample_types = SampleType.order(:name)
		@items = @courier.items.where(sample_type_id: params[:sample_type_id]).order(Arel.sql("CAST(items.serial_number AS UNSIGNED) ASC"))
		respond_to do |format|
      format.js {render file: "couriers/sample_type_items.js.erb"}
      format.html do
        @sample_items_by_serial = @courier.items.with_attached_item_image.order(:id).each_with_object({}) do |item, items|
          items[item.serial_number.to_s] ||= item
        end
      end
      format.json { render file: "couriers/sample_type_items.js.erb" }
    end
	end

	def approve_status
		@courier.update(approved: true)
		redirect_to buyer_courier_path(@buyer, @courier), notice: "Courier was successfully approved and mail was sent to the team members."
		CourierMailer.send_mail(@courier).deliver_later
	end

	def destroy
		@courier.destroy
		redirect_to buyer_couriers_path(@buyer), notice: "Courier was successfully deleted."
	end

	def all_couriers
		@couriers = Courier.where(buyer_id: accessible_buyers.select(:id)).order(:courier_date).includes(:buyer, :team, :items)
	end

	def new_courier
		@buyers = accessible_buyers.order(:name)
		@courier = Courier.new
		@teams = []
	end

	def save_courier
		@buyers = accessible_buyers.order(:name)
		buyer = find_accessible_buyer(courier_params.fetch(:buyer_id))
		@courier = buyer.couriers.build(courier_params.except(:buyer_id))
		if @courier.save
			redirect_to sample_type_items_buyer_courier_path(@courier.buyer, @courier), notice: "Courier was successfully created."
		else
			@teams = buyer.teams.order(:name).pluck(:name, :id)
			render :new_courier, status: :unprocessable_entity
		end
	end

	def undelivered_couriers
		@undelivered_couriers = Courier.pending_delivery(current_user).includes(:team, :items)
	end

	def update_courier_delivery_dates
		couriers = Courier.where(id: params[:courier_ids].keys, buyer_id: accessible_buyers.select(:id))
		delivery_date = Date.new(params[:delivery_date]['(1i)'].to_i,params[:delivery_date]['(2i)'].to_i,params[:delivery_date]['(3i)'].to_i) rescue Date.today
		couriers.update_all(delivery_date: delivery_date, updated_at: Time.current)
		redirect_to undelivered_couriers_path, notice: 'Delivery Date updated successfully.'
	end

	private

	def courier_params
		params.require(:courier).permit(:airway_bill_number, :buyer_comments, :buyer_id, :courier_date, :description, :received_status, :approved, :team_id, :delivery_date, :number_of_items, :airway_bill_image)
	end

	def set_courier
		@courier = @buyer.couriers.find(params[:id])
	end

	def set_buyer
      @buyer = find_accessible_buyer(params[:buyer_id])
    end
end
