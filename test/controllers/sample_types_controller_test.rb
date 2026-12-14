require 'test_helper'

class SampleTypesControllerTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include ControllerTestContext

  setup do
    create_admin_context
    @sample_type = SampleType.create!(name: 'Fit sample')
  end

  test 'admin can view sample types and open the forms' do
    get sample_types_path
    assert_response :success
    assert_includes response.body, @sample_type.name
    get new_sample_type_path, xhr: true
    assert_response :success
    get edit_sample_type_path(@sample_type), xhr: true
    assert_response :success
  end

  test 'admin can create update and remove a sample type' do
    assert_difference('SampleType.count', 1) { post sample_types_path, params: { sample_type: { name: 'New sample' } } }
    assert_redirected_to sample_types_path
    sample = SampleType.find_by!(name: 'New sample')
    patch sample_type_path(sample), params: { sample_type: { name: 'Updated sample' } }
    assert_redirected_to sample_types_path
    assert_equal 'Updated sample', sample.reload.name
    assert_difference('SampleType.count', -1) { delete sample_type_path(sample) }
    assert_redirected_to sample_types_path
  end
end
