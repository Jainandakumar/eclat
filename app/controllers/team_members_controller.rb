class TeamMembersController < ApplicationController
  before_action :ensure_admin
  before_action :set_buyer_and_team
  before_action :set_team_member, only: %i[ show edit update destroy ]

  def index
    @team_members = TeamMember.all
  end

  def show
  end

  def new
    @team_member = TeamMember.new
    respond_to do |format|
      format.js
    end
  end

  def edit
    respond_to do |format|
      format.js
    end
  end

  def create
    @team_member = @team.team_members.build(team_member_params.except(:team_id))
    respond_to do |format|
      if @team_member.save
        format.html { redirect_to @buyer, notice: "Team member was successfully created." }
        format.js { flash[:notice] = "Team member was successfully created."; render js: 'window.location.reload();' }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.js
      end
    end
  end

  def update
    respond_to do |format|
      if @team_member.update(team_member_params)
        format.html { redirect_to @buyer, notice: "Team member was successfully updated." }
        format.js { flash[:notice] = "Team member was successfully updated."; render js: 'window.location.reload();' }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.js
      end
    end
  end

  def destroy
    @team_member.destroy
    respond_to do |format|
      format.html { redirect_to @buyer, notice: "Team member was successfully deleted." }
      format.json { head :no_content }
    end
  end

  private
    def set_team_member
      @team_member = @team.team_members.find(params[:id])
    end

    def team_member_params
      params.require(:team_member).permit(:name, :email, :phone, :team_id)
    end

    def set_buyer_and_team
      @buyer = find_accessible_buyer(params[:buyer_id])
      @team = @buyer.teams.find(params[:team_id])
    end
end
