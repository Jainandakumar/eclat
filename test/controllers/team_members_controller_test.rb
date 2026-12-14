require 'test_helper'

class TeamMembersControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  setup do
    create_admin_context
    @team = @buyer.teams.create!(name: 'Test team')
    @member = @team.team_members.create!(name: 'Existing member', email: 'existing@example.test', phone: '1234567891')
  end

  test 'admin can open the nested team member forms' do
    get new_buyer_team_team_member_path(@buyer, @team), xhr: true
    assert_response :success
    get edit_buyer_team_team_member_path(@buyer, @team, @member), xhr: true
    assert_response :success
  end

  test 'admin can create update and remove a team member' do
    assert_difference('TeamMember.count', 1) do
      post buyer_team_team_members_path(@buyer, @team), params: { team_member: { name: 'New member', email: 'new-member@example.test', phone: '1234567892' } }
    end
    assert_redirected_to buyer_path(@buyer)
    member = @team.team_members.find_by!(email: 'new-member@example.test')
    patch buyer_team_team_member_path(@buyer, @team, member), params: { team_member: { name: 'Updated member' } }
    assert_redirected_to buyer_path(@buyer)
    assert_equal 'Updated member', member.reload.name
    assert_difference('TeamMember.count', -1) { delete buyer_team_team_member_path(@buyer, @team, member) }
    assert_redirected_to buyer_path(@buyer)
  end
end
