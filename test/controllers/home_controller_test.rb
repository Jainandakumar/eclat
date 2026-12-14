require 'test_helper'

class HomeControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  test 'dashboard loads for a signed-in user' do
    create_admin_context
    get root_path
    assert_response :success
    assert_select 'a[href=?]', pending_approval_path
  end

  test 'dashboard requires sign in' do
    get root_path
    assert_redirected_to new_user_session_path
  end
end
