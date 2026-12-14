class RegistrationsController < Devise::RegistrationsController
  before_action :require_admin, only: %i[new create]

  def new
    super
  end

  def create
  	@user = User.new(user_params)
  	@user.password = 'welcome123'
  	@user.password_confirmation = 'welcome123'
    respond_to do |format|
      if @user.save
        format.html { redirect_to users_path, notice: "User was successfully created." }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.js
      end
    end
  end

  def update
    super
  end

  def user_params
	permitted = params.require(:user).permit(:name, :email, :phone, :is_active, :role, buyer_ids: [])
	permitted[:buyer_ids] = Array(permitted[:buyer_ids]).reject(&:blank?)
	permitted
	end

  private

  def require_admin
    return if current_user&.is_admin?

    redirect_to root_path, alert: "You are not authorized to perform that action."
  end
end
