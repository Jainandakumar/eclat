class ApplicationController < ActionController::Base
	include Devise::Controllers::Helpers
  protect_from_forgery with: :exception
  before_action :authenticate_user!
  before_action :configure_permitted_parameters, if: :devise_controller?
  helper_method :current_user

  private

  def accessible_buyers
    @accessible_buyers ||= current_user.is_admin? ? Buyer.all : current_user.buyers
  end

  def find_accessible_buyer(id)
    accessible_buyers.find(id)
  end

  def find_accessible_courier(id)
    Courier.where(buyer_id: accessible_buyers.select(:id)).find(id)
  end

  def ensure_admin
    return if current_user.is_admin?

    redirect_to root_path, alert: "You are not authorized to perform that action."
  end

  def configure_permitted_parameters
    added_attrs = [:phone, :email, :password, :password_confirmation, :remember_me]
    devise_parameter_sanitizer.permit :sign_in, keys: [:login, :password]
    devise_parameter_sanitizer.permit :account_update, keys: added_attrs
  end
end
