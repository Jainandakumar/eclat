require 'test_helper'

class BuyersControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  setup { create_admin_context }

  test 'admin can view vendors and open the vendor forms' do
    get buyers_path
    assert_response :success
    assert_includes response.body, @buyer.name
    get buyer_path(@buyer)
    assert_response :success
    get new_buyer_path, xhr: true
    assert_response :success
    get edit_buyer_path(@buyer), xhr: true
    assert_response :success
  end

  test 'admin can create update and remove a vendor' do
    assert_difference('Buyer.count', 1) do
      post buyers_path, params: { buyer: { name: 'New vendor', address: 'New address', company: Buyer::COMPANY.first, email: Buyer::EMAILS.first } }
    end
    assert_redirected_to buyers_path
    buyer = Buyer.find_by!(name: 'New vendor')
    patch buyer_path(buyer), params: { buyer: { name: 'Updated vendor' } }
    assert_redirected_to buyers_path
    assert_equal 'Updated vendor', buyer.reload.name
    assert_difference('Buyer.count', -1) { delete buyer_path(buyer) }
    assert_redirected_to buyers_path
  end

  test 'invalid vendor details are rejected in the modal' do
    assert_no_difference('Buyer.count') { post buyers_path, params: { buyer: { name: '', address: '' } }, xhr: true }
    assert_response :success
    assert_includes response.body, 'Name can'
  end
end
