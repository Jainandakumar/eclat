require 'test_helper'

class TeamsControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  setup do
    create_admin_context
    @team = @buyer.teams.create!(name: 'Existing team')
  end

  test 'admin can open the nested team forms' do
    get new_buyer_team_path(@buyer), xhr: true
    assert_response :success
    get edit_buyer_team_path(@buyer, @team), xhr: true
    assert_response :success
  end

  test 'admin can create update and remove a team' do
    assert_difference('Team.count', 1) { post buyer_teams_path(@buyer), params: { team: { name: 'New team' } } }
    assert_redirected_to buyer_path(@buyer)
    team = @buyer.teams.find_by!(name: 'New team')
    patch buyer_team_path(@buyer, team), params: { team: { name: 'Updated team' } }
    assert_redirected_to buyer_path(@buyer)
    assert_equal 'Updated team', team.reload.name
    assert_difference('Team.count', -1) { delete buyer_team_path(@buyer, team) }
    assert_redirected_to buyer_path(@buyer)
  end
end
