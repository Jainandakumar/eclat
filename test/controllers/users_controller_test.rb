require 'test_helper'

class UsersControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  setup { create_admin_context }

  test 'admin can view staff and open new and edit forms' do
    get users_path
    assert_response :success
    assert_includes response.body, @admin.name
    get new_user_path, xhr: true
    assert_response :success
    get edit_user_path(@admin), xhr: true
    assert_response :success
  end

  test 'admin can create update and remove staff' do
    assert_difference('User.count', 1) do
      post create_staff_path, params: { user: { name: 'Test staff', email: 'staff@example.test', phone: '1234567891', password: 'staffpass123', password_confirmation: 'staffpass123', is_active: true, role: 'Staff', buyer_ids: [@buyer.id] } }
    end
    assert_redirected_to users_path
    staff = User.find_by!(email: 'staff@example.test')
    assert staff.valid_password?('staffpass123')
    assert_includes staff.buyer_ids.map(&:to_s), @buyer.id.to_s
    patch user_path(staff), params: { user: { name: 'Updated staff', buyer_ids: [@buyer.id.to_s] } }
    assert_redirected_to users_path
    assert_equal 'Updated staff', staff.reload.name
    assert_difference('User.count', -1) { delete user_path(staff) }
    assert_redirected_to users_path
  end

  test 'staff form reports validation errors without creating an account' do
    assert_no_difference('User.count') do
      post create_staff_path, xhr: true, params: { user: { name: 'Test staff', email: 'invalid', phone: '1234567891', password: 'staffpass123', password_confirmation: 'different' } }
    end
    assert_response :unprocessable_entity
    assert_includes response.body, 'Password confirmation'
  end

  test 'staff can be created through the remote form' do
    assert_difference('User.count', 1) do
      post create_staff_path, xhr: true, params: { user: { name: 'Remote staff', email: 'remote@example.test', phone: '1234567892', password: 'staffpass123', password_confirmation: 'staffpass123', is_active: true } }
    end
    assert_redirected_to users_path
    assert User.find_by!(email: 'remote@example.test').valid_password?('staffpass123')
  end

  test 'staff creation requires an administrator' do
    @admin.update!(is_admin: false)
    assert_no_difference('User.count') do
      post create_staff_path, params: { user: { name: 'Other staff', email: 'other@example.test', phone: '1234567893', password: 'staffpass123', password_confirmation: 'staffpass123' } }
    end
    assert_redirected_to root_path
  end
end
