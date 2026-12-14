class UsersController < ApplicationController
  before_action :ensure_admin
  before_action :set_user, only: %i[edit update destroy]
  before_action :load_buyers, only: %i[new edit update create]

  def index
    @users = User.order(:name)
    @buyer_names_by_user = buyer_names_by_user(@users)
    respond_to do |format|
      format.js { render "users/index.js.erb" }
      format.html
    end
  end

  def new
    @user = User.new
    respond_to :js
  end

  def edit
    respond_to :js
  end

  def create
    @user = User.new(user_params.merge(params.require(:user).permit(:password, :password_confirmation)))
    if @user.save
      redirect_to users_path, notice: "Staff was successfully created."
    else
      respond_to do |format|
        format.js { render :create, status: :unprocessable_entity }
        format.html { render plain: @user.errors.full_messages.join(', '), status: :unprocessable_entity }
      end
    end
  end

  def update
    params[:user][:buyer_ids].reject!(&:empty?) if params[:user][:buyer_ids].present?
    if @user.update(user_params)
      redirect_to users_path, notice: "Staff was successfully updated."
    else
      respond_to do |format|
        format.js { render :update, status: :unprocessable_entity }
        format.html { render plain: @user.errors.full_messages.join(', '), status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @user.destroy
    redirect_to users_url, notice: "Staff was successfully removed."
  end

  private

  def set_user
    @user = User.find(params[:id])
  end

  def user_params
    params.require(:user).permit(:name, :phone, :is_active, :role, :email, buyer_ids: [])
  end

  def load_buyers
    @buyers = Buyer.order(:name)
  end

  def buyer_names_by_user(users)
    buyer_ids = users.flat_map { |user| Array(user.buyer_ids) }.compact.map(&:to_i).uniq
    buyer_names = Buyer.where(id: buyer_ids).order(:name).pluck(:id, :name).to_h

    users.to_h do |user|
      names = Array(user.buyer_ids).filter_map { |buyer_id| buyer_names[buyer_id.to_i] }.sort
      [user.id, names.join(', ')]
    end
  end

  def ensure_admin
    redirect_to root_path unless current_user.is_admin
  end
end
