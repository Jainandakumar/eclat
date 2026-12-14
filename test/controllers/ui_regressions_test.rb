require 'test_helper'
require 'zip'

class UiRegressionsTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(name: 'Report test user', email: 'report-test@example.com', phone: '1234567890', password: 'password123', is_active: true, buyer_ids: [])
    @buyer = Buyer.create!(name: 'Report test vendor', address: 'Test address')
    @other_buyer = Buyer.create!(name: 'Other test vendor', address: 'Test address')
    @team = Team.create!(name: 'Report test team', buyer: @buyer)
    @courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'TEST-REPORT-001', courier_date: Date.current, number_of_items: 30)
    @sample_type = SampleType.create!(name: 'Report test sample')
    30.times do |index|
      Item.create!(courier: @courier, sample_type: @sample_type, description: "Report item #{index}", number_of_samples: 1)
    end
    @user.update!(buyer_ids: [@buyer.id])
    sign_in @user
  end

  test 'report searches all pages and retains filters for pagination and sorting' do
    get reports_path, params: { query: 'Report item 29' }
    assert_response :success
    assert_includes response.body, 'Report item 29'
    assert_not_includes response.body, 'Report item 28'

    get reports_path, params: { filters: { vendor: 'Report test vendor' }, sort: 'description', direction: 'asc' }
    assert_response :success
    assert_select 'a[href*="page=2"][href*="filters%5Bvendor%5D"]'
    assert_select 'a[href*="sort=description"][href*="direction=desc"]'

    get reports_path, params: { filters: { vendor: 'Other test vendor' } }
    assert_response :success
    assert_not_includes response.body, 'TEST-REPORT-001'
  end

  test 'report filters delivery dates inclusively and retains the range when sorting and paging' do
    @courier.update!(delivery_date: Date.new(2026, 3, 10))
    {
      'before' => Date.new(2026, 3, 9),
      'start' => Date.new(2026, 3, 10),
      'end' => Date.new(2026, 3, 20),
      'after' => Date.new(2026, 3, 21),
      'undelivered' => nil
    }.each do |name, date|
      courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: "RANGE-#{name}", courier_date: Date.current, delivery_date: date, number_of_items: 1)
      Item.create!(courier: courier, sample_type: @sample_type, description: "Range item #{name}", number_of_samples: 1)
    end

    get reports_path, params: { query: 'Range item', delivery_from: '2026-03-10', delivery_to: '2026-03-20' }
    assert_response :success
    assert_includes response.body, 'Range item start'
    assert_includes response.body, 'Range item end'
    assert_not_includes response.body, 'Range item before'
    assert_not_includes response.body, 'Range item after'
    assert_not_includes response.body, 'Range item undelivered'
    assert_select 'input[type=date][name=delivery_from][value=?]', '2026-03-10'
    assert_select 'input[type=date][name=delivery_to][value=?]', '2026-03-20'

    get reports_path, params: { query: 'Range item', delivery_from: '2026-03-20' }
    assert_includes response.body, 'Range item end'
    assert_includes response.body, 'Range item after'
    assert_not_includes response.body, 'Range item start'

    get reports_path, params: { query: 'Range item', delivery_to: '2026-03-10' }
    assert_includes response.body, 'Range item before'
    assert_includes response.body, 'Range item start'
    assert_not_includes response.body, 'Range item end'

    get reports_path, params: { filters: { vendor: @buyer.name }, delivery_from: '2026-03-10', delivery_to: '2026-03-20' }
    assert_select 'a[href*="page=2"][href*="delivery_from=2026-03-10"][href*="delivery_to=2026-03-20"]'
    assert_select 'a[href*="sort=description"][href*="delivery_from=2026-03-10"][href*="delivery_to=2026-03-20"]'
  end

  test 'report explains invalid delivery date ranges' do
    get reports_path, params: { delivery_from: '2026-03-21', delivery_to: '2026-03-10' }
    assert_response :success
    assert_select '.report-filters__errors', text: /Delivery from must be on or before delivery to/
    assert_select '#table_id', text: /No matching items found/

    get reports_path, params: { delivery_from: '2026-02-30' }
    assert_response :success
    assert_select '.report-filters__errors', text: /Delivery from must be a valid date/
    assert_select '#table_id', text: /No matching items found/
  end

  test 'items report excel contains the full accessible report with readable columns' do
    item = @courier.items.first
    item.update!(description: '=1+1', number_of_samples: 3, buyer_comments: 'Review note')
    @courier.update!(delivery_date: Date.new(2026, 3, 26))
    other_team = Team.create!(name: 'Private report team', buyer: @other_buyer)
    other_courier = Courier.create!(buyer: @other_buyer, team: other_team, airway_bill_number: 'PRIVATE-REPORT', courier_date: Date.current, number_of_items: 1)
    Item.create!(courier: other_courier, sample_type: @sample_type, description: 'Private report item')

    get download_report_path(format: :xlsx)
    assert_response :success
    assert_includes response.media_type, 'spreadsheetml'
    Zip::File.open_buffer(response.body) do |zip|
      sheet = Nokogiri::XML(zip.read('xl/worksheets/sheet1.xml'))
      rows = sheet.xpath('//*[local-name()="sheetData"]/*[local-name()="row"]')
      headers = rows.first.xpath('.//*[local-name()="t"]').map(&:text)
      assert_equal ReportsController::REPORT_COLUMNS.values.map(&:first), headers
      assert_equal 31, rows.size
      text = sheet.xpath('//*[local-name()="t"]').map(&:text).join(' | ')
      assert_includes text, '=1+1'
      assert_includes text, 'Review note'
      assert_includes text, @buyer.name
      assert_not_includes text, 'Private report item'
      assert_empty sheet.xpath('//*[local-name()="f"]')
    end
  end

  test 'saving vendor comments updates only items in scope' do
    item = @courier.items.first
    adapter = DataAdapters::ItemAdapter.new(@courier.items.where(buyer_approved: ''))
    adapter.update_pending_buyer_comments(item.id.to_s => { 'buyer_approved' => 'Approved', 'remarks' => 'Reviewed' })
    assert_equal 'Approved', item.reload.buyer_approved
    assert_equal 'Reviewed', item.remarks

    assert_raises(ActiveRecord::RecordNotFound) do
      adapter.update_pending_buyer_comments(item.id.to_s => { 'buyer_approved' => 'Pending', 'remarks' => 'Changed' })
    end
    assert_equal 'Approved', item.reload.buyer_approved
  end

  test 'vendor review saves approve and reject decisions and their remarks' do
    @courier.update!(delivery_date: Date.current)
    approved, rejected, untouched = @courier.items.order(:id).limit(3).to_a
    get pending_buyer_comments_buyer_path(@buyer)
    assert_response :success
    assert_select 'select[name=?] option[value=?]', "items[#{approved.id}][buyer_approved]", 'Approved', text: 'Approve'
    assert_select 'select[name=?] option[value=?]', "items[#{rejected.id}][buyer_approved]", 'Pending', text: 'Reject'

    post update_pending_buyer_comments_buyer_path(@buyer), params: { items: {
      approved.id.to_s => { buyer_approved: 'Approved', remarks: 'Looks good' },
      rejected.id.to_s => { buyer_approved: 'Pending', remarks: 'Needs revision' },
      untouched.id.to_s => { buyer_approved: '', remarks: 'Not selected' }
    } }
    assert_redirected_to pending_buyer_comments_buyer_path(@buyer)
    assert_equal 'Approved', approved.reload.buyer_approved
    assert_equal 'Looks good', approved.remarks
    assert_equal 'Pending', rejected.reload.buyer_approved
    assert_equal 'Needs revision', rejected.remarks
    assert_equal '', untouched.reload.buyer_approved
    assert_not_equal 'Not selected', untouched.remarks
    assert_includes Item.approved(@user), approved
    assert_includes Item.pending(@user), rejected
  end

  test 'vendor review accepts decisions from an already open form and rejects out of scope items' do
    @courier.update!(delivery_date: Date.current)
    approved, rejected, untouched = @courier.items.order(:id).limit(3).to_a
    post update_pending_buyer_comments_buyer_path(@buyer), params: { items: {
      approved.id.to_s => { buyer_approved: 'Approve', remarks: 'Cached approve' },
      rejected.id.to_s => { buyer_approved: 'Reject', remarks: 'Cached reject' }
    } }
    assert_equal 'Approved', approved.reload.buyer_approved
    assert_equal 'Pending', rejected.reload.buyer_approved
    assert_equal 'Cached reject', rejected.remarks

    other_team = Team.create!(name: 'Private review team', buyer: @other_buyer)
    other_courier = Courier.create!(buyer: @other_buyer, team: other_team, airway_bill_number: 'PRIVATE-REVIEW', courier_date: Date.current, delivery_date: Date.current, number_of_items: 1)
    private_item = Item.create!(courier: other_courier, sample_type: @sample_type, buyer_approved: '', description: 'Private item')
    post update_pending_buyer_comments_buyer_path(@buyer), params: { items: {
      untouched.id.to_s => { buyer_approved: 'Approved', remarks: 'Should not save' },
      private_item.id.to_s => { buyer_approved: 'Pending', remarks: 'Should not save' }
    } }
    assert_equal '', untouched.reload.buyer_approved
    assert_equal '', private_item.reload.buyer_approved
    assert_match(/Failed to update items/, flash[:alert])
  end

  test 'vendor comments page shows sample details and saves the date and comments' do
    item = @courier.items.first
    item.update!(serial_number: '1', description: 'Sample description', number_of_samples: 3, buyer_comments: 'Earlier comment')
    item.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'sample.jpg', content_type: 'image/jpeg')
    @courier.update!(delivery_date: Date.new(2026, 3, 17))

    get edit_delivery_items_buyer_courier_items_path(@buyer, @courier)
    assert_response :success
    assert_select '.vendor-comments__table th', text: 'Description'
    assert_select '.vendor-comments__table th', text: 'Samples'
    assert_select '.vendor-comments__table th', text: 'Photo'
    assert_select '.vendor-comments__table td', text: 'Sample description'
    assert_select '.vendor-comments__table td', text: '3'
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Sample description photo'
    assert_select 'textarea[name=?]', "items[#{item.id}][buyer_comments]", text: 'Earlier comment'
    assert_select 'select[name=?] option[selected][value=?]', 'courier[delivery_date(1i)]', '2026'

    @courier.update!(delivery_date: nil)
    get edit_delivery_items_buyer_courier_items_path(@buyer, @courier)
    assert_select 'select[name=?] option[selected][value=?]', 'courier[delivery_date(1i)]', Date.current.year.to_s
    assert_select 'select[name=?] option[selected][value=?]', 'courier[delivery_date(2i)]', Date.current.month.to_s
    assert_select 'select[name=?] option[selected][value=?]', 'courier[delivery_date(3i)]', Date.current.day.to_s

    post update_delivery_items_buyer_courier_items_path(@buyer, @courier), params: {
      courier: { 'delivery_date(1i)' => '2026', 'delivery_date(2i)' => '4', 'delivery_date(3i)' => '8' },
      items: { item.id.to_s => { buyer_comments: 'Updated comment' } }
    }
    assert_redirected_to buyer_courier_path(@buyer, @courier)
    assert_equal 'Updated comment', item.reload.buyer_comments
    assert item.received_status
    assert_equal Date.new(2026, 4, 8), @courier.reload.delivery_date
  end

  test 'reminder remarks accept submitted parameters and update the selected vendor items' do
    item = @courier.items.first
    remarks = ActionController::Parameters.new('0' => { item.id.to_s => 'Reminder note' })
    ItemsController.new.send(:update_reminder_remarks!, @buyer, remarks)
    assert_equal 'Reminder note', item.reload.remarks

    assert_raises(ActiveRecord::RecordNotFound) do
      ItemsController.new.send(:update_reminder_remarks!, @other_buyer, remarks)
    end
  end

  test 'pending approval lists each accessible pending item with its details and approval link' do
    @courier.update!(delivery_date: Date.new(2026, 3, 26))
    items = @courier.items.order(:id).limit(2).to_a
    items.first.update!(buyer_approved: 'Pending', remarks: 'First remark')
    items.last.update!(buyer_approved: 'Pending', remarks: 'Second remark')
    items.first.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'sample.jpg', content_type: 'image/jpeg')

    other_team = Team.create!(name: 'Other test team', buyer: @other_buyer)
    other_courier = Courier.create!(buyer: @other_buyer, team: other_team, airway_bill_number: 'TEST-OTHER-001', courier_date: Date.current, number_of_items: 1)
    Item.create!(courier: other_courier, sample_type: @sample_type, description: 'Private item', buyer_approved: 'Pending')

    get pending_approval_path
    assert_response :success
    assert_select '#pending_approval_table_id tbody tr', count: 2
    assert_select '#pending_approval_table_id th', text: 'Description'
    assert_select '#pending_approval_table_id th', text: 'Image'
    assert_select '#pending_approval_table_id th', text: 'Remarks'
    assert_select '#pending_approval_table_id th', text: 'No of items', count: 0
    assert_select '#pending_approval_table_id img[alt=?]', "#{items.first.description} photo"
    assert_select '#pending_approval_table_id a[href=?]', pending_buyer_approval_buyer_path(@buyer, courier_id: @courier.id), count: 2
    assert_includes response.body, 'First remark'
    assert_includes response.body, 'Second remark'
    assert_not_includes response.body, 'Private item'
  end

  test 'approval and vendor comments display placeholders for unavailable images' do
    @courier.update!(delivery_date: Date.current)
    first, second = @courier.items.order(:id).limit(2).to_a
    first.update!(buyer_approved: 'Pending')
    second.update!(buyer_approved: 'Pending')
    first.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'sample.jpg', content_type: 'image/jpeg')
    unavailable = Object.new
    unavailable.define_singleton_method(:get_image) { |*| nil }

    ImagesPresenter.stub(:new, unavailable) do
      get pending_approval_path
      assert_response :success
      assert_select "tr[data-item-id='#{first.id}']", text: /Image unavailable/
      assert_select "tr[data-item-id='#{second.id}']", text: /No preview/
      assert_select '#pending_approval_table_id img', count: 0

      get edit_delivery_items_buyer_courier_items_path(@buyer, @courier)
      assert_response :success
      assert_select '.vendor-comments__no-photo', text: 'Image unavailable'
      assert_select '.vendor-comments__no-photo', text: 'No photo'
      assert_select '.vendor-comments__table img', count: 0
    end
  end

  test 'pending approval excel exports selected matching items and excludes inaccessible or approved items' do
    first, second, approved = @courier.items.order(:id).limit(3).to_a
    first.update!(buyer_approved: 'Pending', description: '=1+1', remarks: 'First remark')
    second.update!(buyer_approved: 'Pending', description: 'Second pending item')
    approved.update!(buyer_approved: 'Approved', description: 'Approved item')
    first.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'sample.jpg', content_type: 'image/jpeg')
    other_team = Team.create!(name: 'Private team', buyer: @other_buyer)
    other_courier = Courier.create!(buyer: @other_buyer, team: other_team, airway_bill_number: 'PRIVATE-EXPORT', courier_date: Date.current, number_of_items: 1)
    private_item = Item.create!(courier: other_courier, sample_type: @sample_type, buyer_approved: 'Pending', description: 'Private item')

    get pending_approval_path
    assert_select 'form.pending-approval-export input[type=submit][value=?]', 'Download Excel'
    assert_select 'tr[data-item-id=?]', first.id.to_s

    post export_pending_approval_path, params: { filtered: '1', item_ids: [first.id, approved.id, private_item.id].join(',') }
    assert_response :success
    assert_includes response.media_type, 'spreadsheetml'
    assert_match(/attachment.*Pending/, response.headers['Content-Disposition'])
    Zip::File.open_buffer(response.body) do |zip|
      sheet = Nokogiri::XML(zip.read('xl/worksheets/sheet1.xml'))
      text = sheet.xpath('//*[local-name()="t"]').map(&:text).join(' | ')
      assert_includes text, '=1+1'
      assert_includes text, 'First remark'
      assert_not_includes text, 'View image'
      assert_not_includes text, 'Second pending item'
      assert_not_includes text, 'Approved item'
      assert_not_includes text, 'Private item'
      assert_empty sheet.xpath('//*[local-name()="f"]')
      media = zip.entries.select { |entry| entry.name.start_with?('xl/media/') }
      assert_equal 1, media.size
      assert_operator media.first.get_input_stream.read.bytesize, :>, 0
      drawing = Nokogiri::XML(zip.read('xl/drawings/drawing1.xml'))
      assert_equal '4', drawing.at_xpath('//*[local-name()="from"]/*[local-name()="col"]').text
      assert_equal '1', drawing.at_xpath('//*[local-name()="from"]/*[local-name()="row"]').text
    end

    post export_pending_approval_path, params: { filtered: '1', item_ids: '' }
    assert_response :success
    Zip::File.open_buffer(response.body) do |zip|
      sheet = Nokogiri::XML(zip.read('xl/worksheets/sheet1.xml'))
      assert_equal 1, sheet.xpath('//*[local-name()="sheetData"]/*[local-name()="row"]').size
    end

    post export_pending_approval_path
    assert_response :success
    Zip::File.open_buffer(response.body) do |zip|
      sheet = Nokogiri::XML(zip.read('xl/worksheets/sheet1.xml'))
      text = sheet.xpath('//*[local-name()="t"]').map(&:text).join(' | ')
      assert_includes text, 'Second pending item'
      assert_not_includes text, 'Private item'
    end

    @courier.items.update_all(buyer_approved: 'Pending')
    second.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'second.jpg', content_type: 'image/jpeg')
    ids = @courier.items.order(id: :desc).pluck(:id)
    post export_pending_approval_path, params: { filtered: '1', item_ids: ids.join(',') }
    assert_response :success
    Zip::File.open_buffer(response.body) do |zip|
      sheet = Nokogiri::XML(zip.read('xl/worksheets/sheet1.xml'))
      assert_equal 31, sheet.xpath('//*[local-name()="sheetData"]/*[local-name()="row"]').size
      assert_equal 2, zip.entries.count { |entry| entry.name.start_with?('xl/media/') }
      drawing = Nokogiri::XML(zip.read('xl/drawings/drawing1.xml'))
      assert_equal ['29', '30'], drawing.xpath('//*[local-name()="from"]/*[local-name()="row"]').map(&:text)
    end
  end

  test 'courier and review images link to their original files for preview' do
    item = @courier.items.first
    item.update!(serial_number: '1', description: 'Preview sample', buyer_approved: 'Pending')
    item.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'item.jpg', content_type: 'image/jpeg')
    @courier.airway_bill_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'bill.jpg', content_type: 'image/jpeg')

    get buyer_courier_path(@buyer, @courier)
    assert_response :success
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Item 1 photo'
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(@courier.airway_bill_image.blob, disposition: 'inline'), 'Airway bill image'
    assert_select '#imagePreviewModal[role=dialog]', count: 1

    @courier.update!(delivery_date: Date.current)
    get pending_approval_path
    assert_response :success
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Preview sample photo'

    get pending_buyer_approval_buyer_path(@buyer, courier_id: @courier.id)
    assert_response :success
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Preview sample photo'

    item.update!(buyer_approved: '')
    get pending_buyer_comments_buyer_path(@buyer)
    assert_response :success
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Preview sample photo'

    item.update!(buyer_approved: 'Approved')
    get buyer_approved_items_buyer_path(@buyer, courier_id: @courier.id)
    assert_response :success
    assert_select 'a[data-image-preview][href=?] img[alt=?]', rails_blob_path(item.item_image.blob, disposition: 'inline'), 'Preview sample photo'
  end

  test 'new courier loads teams for an accessible vendor and retains the selection on validation errors' do
    get get_teams_buyer_path(@buyer), xhr: true, as: :json
    assert_response :success
    assert_includes response.parsed_body.fetch('teams').map { |team| team.fetch('id') }, @team.id

    get get_teams_buyer_path(@other_buyer), xhr: true, as: :json
    assert_response :not_found

    post save_courier_path, params: { courier: { buyer_id: @buyer.id, team_id: @team.id, airway_bill_number: '', courier_date: Date.current, number_of_items: 1 } }
    assert_response :unprocessable_entity
    assert_select '#courier_buyer_id option[selected][value=?]', @buyer.id.to_s
    assert_select '#courier_team_id option[selected][value=?]', @team.id.to_s
    assert_select '.courier-create__errors', text: /Airway bill number/
  end

  test 'new courier saves and proceeds to add samples' do
    assert_difference('Courier.count', 1) do
      post save_courier_path, params: { courier: { buyer_id: @buyer.id, team_id: @team.id, airway_bill_number: 'NEW-TEST-001', courier_date: Date.current, number_of_items: 2 } }
    end
    assert_redirected_to sample_type_items_buyer_courier_path(@buyer, Courier.find_by!(airway_bill_number: 'NEW-TEST-001'))
  end

  test 'vendor courier form retains selections on errors and saves with an attachment' do
    get new_buyer_courier_path(@buyer)
    assert_response :success
    assert_select '.courier-create__vendor', text: @buyer.name
    assert_select 'select[name=?] option[value=?]', 'courier[team_id]', @team.id.to_s
    assert_select 'input[type=file][name=?]', 'courier[airway_bill_image]'

    post buyer_couriers_path(@buyer), params: { courier: { team_id: @team.id, airway_bill_number: '', courier_date: Date.current, number_of_items: 2, description: 'Retained description' } }
    assert_response :unprocessable_entity
    assert_select '#courier_team_id option[selected][value=?]', @team.id.to_s
    assert_select 'textarea[name=?]', 'courier[description]', text: 'Retained description'
    assert_select '.courier-create__errors', text: /Airway bill number/

    upload = fixture_file_upload(Rails.root.join('app/assets/images/ei_logo.jpg'), 'image/jpeg')
    assert_difference('Courier.count', 1) do
      post buyer_couriers_path(@buyer), params: { courier: { team_id: @team.id, airway_bill_number: 'VENDOR-TEST-001', courier_date: Date.current, number_of_items: 2, description: 'Test description', airway_bill_image: upload } }
    end
    courier = Courier.find_by!(airway_bill_number: 'VENDOR-TEST-001')
    assert_redirected_to sample_type_items_buyer_courier_path(@buyer, courier)
    assert_equal @buyer.id, courier.buyer_id
    assert_equal 'Test description', courier.description
    assert courier.airway_bill_image.attached?
  end

  test 'change password retains validation and accepts the current password' do
    get edit_user_registration_path
    assert_response :success
    assert_select 'input[name=?][autocomplete=?]', 'user[current_password]', 'current-password'
    assert_select 'input[name=?][autocomplete=?]', 'user[password]', 'new-password'
    assert_select 'input[name=?][autocomplete=?]', 'user[password_confirmation]', 'new-password'

    put user_registration_path, params: { user: { current_password: 'wrong-password', password: 'new-password123', password_confirmation: 'new-password123' } }
    assert_response :success
    assert_select '.courier-create__errors', text: /Current password/
    assert @user.reload.valid_password?('password123')

    put user_registration_path, params: { user: { current_password: 'password123', password: 'new-password123', password_confirmation: 'new-password123' } }
    assert_response :redirect
    assert @user.reload.valid_password?('new-password123')
  end

  test 'sample type popup handles invalid and successful remote saves' do
    @user.update!(is_admin: true)
    assert_no_difference('SampleType.count') do
      post sample_types_path, params: { sample_type: { name: '' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Name can'

    assert_difference('SampleType.count', 1) do
      post sample_types_path, params: { sample_type: { name: 'Popup test sample' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Popup test sample'
    assert_includes response.body, 'Sample type was successfully created'

    patch sample_type_path(@sample_type), params: { sample_type: { name: 'Updated test sample' } }, xhr: true
    assert_response :success
    assert_equal 'Updated test sample', @sample_type.reload.name
    assert_includes response.body, 'Sample type was successfully updated'
  end

  test 'vendor popup handles invalid and successful remote saves' do
    @user.update!(is_admin: true)
    assert_no_difference('Buyer.count') do
      post buyers_path, params: { buyer: { name: '', address: '' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Name can'
    assert_includes response.body, 'Address can'

    assert_difference('Buyer.count', 1) do
      post buyers_path, params: { buyer: { name: 'Popup test vendor', address: 'Test address', company: Buyer::COMPANY.first, email: Buyer::EMAILS.first } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Popup test vendor'
    assert_includes response.body, 'Vendor was successfully created'

    patch buyer_path(@buyer), params: { buyer: { name: 'Updated test vendor' } }, xhr: true
    assert_response :success
    assert_equal 'Updated test vendor', @buyer.reload.name
    assert_includes response.body, 'Vendor was successfully updated'
  end

  test 'team popup handles validation and successful remote saves' do
    @user.update!(is_admin: true)
    assert_no_difference('Team.count') do
      post buyer_teams_path(@buyer), params: { team: { name: '' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Name can'

    assert_difference('Team.count', 1) do
      post buyer_teams_path(@buyer), params: { team: { name: 'Popup test team' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'window.location.reload()'
    assert_equal @buyer.id, Team.find_by!(name: 'Popup test team').buyer_id

    patch buyer_team_path(@buyer, @team), params: { team: { name: 'Updated popup team' } }, xhr: true
    assert_response :success
    assert_equal 'Updated popup team', @team.reload.name
    assert_includes response.body, 'window.location.reload()'
  end

  test 'team member popup handles validation and successful remote saves' do
    @user.update!(is_admin: true)
    assert_no_difference('TeamMember.count') do
      post buyer_team_team_members_path(@buyer, @team), params: { team_member: { name: '', email: '' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'Name can'
    assert_includes response.body, 'Email can'

    assert_difference('TeamMember.count', 1) do
      post buyer_team_team_members_path(@buyer, @team), params: { team_member: { name: 'Popup member', email: 'popup@example.com', phone: '1234567890' } }, xhr: true
    end
    assert_response :success
    assert_includes response.body, 'window.location.reload()'
    member = @team.team_members.find_by!(email: 'popup@example.com')
    patch buyer_team_team_member_path(@buyer, @team, member), params: { team_member: { name: 'Updated member' } }, xhr: true
    assert_response :success
    assert_equal 'Updated member', member.reload.name
    assert_includes response.body, 'window.location.reload()'
  end

  test 'staff popup renders fields and preserves inactive status when editing' do
    @user.update!(is_admin: true)
    staff = User.create!(name: 'Inactive staff', email: 'inactive@example.com', phone: '5551234567', password: 'password123', is_active: false, role: 'Staff', buyer_ids: [@buyer.id])

    get new_user_path, xhr: true
    assert_response :success
    assert_includes response.body, 'Add staff'
    assert_includes response.body, 'user[buyer_ids][]'

    get edit_user_path(staff), xhr: true
    assert_response :success
    assert_includes response.body, 'Edit staff'
    assert_includes response.body, 'inactive@example.com'
    checkbox = response.body[/<input type=\\"checkbox\\"[^>]*id=\\"user_is_active\\"[^>]*>/]
    assert checkbox
    assert_not_includes checkbox, 'checked='

    patch user_path(staff), params: { user: { name: 'Updated staff', email: staff.email, phone: staff.phone, is_active: '0', role: 'Staff', buyer_ids: [@buyer.id.to_s] } }, xhr: true
    assert_response :success
    assert_equal 'Updated staff', staff.reload.name
    assert_not staff.is_active

    assert_difference('User.count', 1) do
      post users_path, params: { user: { name: 'New staff member', email: 'new-staff@example.com', phone: '5551234568', is_active: '1', role: 'Staff', buyer_ids: [@buyer.id.to_s] } }, xhr: true
    end
    assert_response :success
    assert_includes User.find_by!(email: 'new-staff@example.com').buyer_ids.map(&:to_s), @buyer.id.to_s
  end

  test 'edit courier popup handles validation and successful remote saves' do
    get edit_buyer_courier_path(@buyer, @courier), xhr: true
    assert_response :success
    assert_includes response.body, 'Edit courier'
    assert_includes response.body, @courier.airway_bill_number

    patch buyer_courier_path(@buyer, @courier), params: { courier: { airway_bill_number: '' } }, xhr: true
    assert_response :success
    assert_includes response.body, 'Airway bill number'
    assert_equal 'TEST-REPORT-001', @courier.reload.airway_bill_number

    patch buyer_courier_path(@buyer, @courier), params: { courier: { airway_bill_number: 'UPDATED-COURIER', description: 'Updated description', number_of_items: 2 } }, xhr: true
    assert_response :success
    assert_includes response.body, 'window.location.reload()'
    assert_equal 'UPDATED-COURIER', @courier.reload.airway_bill_number
    assert_equal 'Updated description', @courier.description
    assert_equal 2, @courier.number_of_items
  end

  test 'sample entry retains existing data and photos and saves new rows' do
    courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'SAMPLES-TEST-001', courier_date: Date.current, number_of_items: 2)
    item = courier.items.create!(serial_number: '1', sample_type: @sample_type, description: 'Existing sample', number_of_samples: 2)
    item.item_image.attach(io: File.open(Rails.root.join('app/assets/images/ei_logo.jpg')), filename: 'existing.jpg', content_type: 'image/jpeg')
    existing_blob_id = item.item_image.blob.id

    get sample_type_items_buyer_courier_path(@buyer, courier)
    assert_response :success
    assert_select '.sample-entry__table tbody tr', count: 2
    assert_select 'textarea[name=?]', 'items[1][description]', text: 'Existing sample'
    assert_select 'select[name=?] option[selected][value=?]', 'items[1][sample_type_id]', @sample_type.id.to_s
    assert_includes response.body, 'Existing photo kept unless replaced.'
    assert_select 'input[type=file][name=?]', 'items[2][item_image]'

    upload = fixture_file_upload(Rails.root.join('app/assets/images/ei_logo.jpg'), 'image/jpeg')
    assert_difference('Item.count', 1) do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { serial_number: '1', sample_type_id: @sample_type.id, description: 'Updated sample', number_of_samples: 3 },
        '2' => { serial_number: '2', sample_type_id: @sample_type.id, description: 'New sample', number_of_samples: 1, item_image: upload }
      } }
    end
    assert_redirected_to buyer_courier_path(@buyer, courier)
    assert_equal 'Updated sample', item.reload.description
    assert_equal existing_blob_id, item.item_image.blob.id
    assert courier.items.find_by!(serial_number: '2').item_image.attached?
  end

  test 'sample entry reports incomplete rows without changing existing items or losing entered text' do
    courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'INVALID-SAMPLES', courier_date: Date.current, number_of_items: 2)
    item = courier.items.create!(serial_number: '1', sample_type: @sample_type, description: 'Original', number_of_samples: 1)
    upload = fixture_file_upload(Rails.root.join('app/assets/images/ei_logo.jpg'), 'image/jpeg')

    assert_no_difference('Item.count') do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { serial_number: '1', sample_type_id: @sample_type.id, description: 'Keep this text', number_of_samples: 'dfdsf', item_image: upload },
        '2' => { serial_number: '2', sample_type_id: '', description: 'Second row', number_of_samples: '' }
      } }
    end

    assert_response :unprocessable_entity
    assert_equal 'Original', item.reload.description
    assert_equal 1, item.number_of_samples
    assert_not item.item_image.attached?
    assert_select '.sample-entry__error-list', text: /Item 1: Enter a whole number/
    assert_select '.sample-entry__error-list', text: /Item 2: Select a valid sample type/
    assert_select 'input[name=?][value=?][aria-invalid=true]', 'items[1][number_of_samples]', 'dfdsf'
    assert_select 'select[name=?][aria-invalid=true]', 'items[2][sample_type_id]'
    assert_select 'textarea[name=?]', 'items[1][description]', text: 'Keep this text'
    assert_select 'textarea[name=?]', 'items[2][description]', text: 'Second row'
    assert_includes response.body, 'Please select your photo files again'
  end

  test 'sample entry rejects unknown sample types and missing rows on the server' do
    courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'MISSING-SAMPLES', courier_date: Date.current, number_of_items: 2)
    assert_no_difference('Item.count') do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { serial_number: '1', sample_type_id: '999999999', description: 'Unknown type', number_of_samples: '' }
      } }
    end
    assert_response :unprocessable_entity
    assert_select '.sample-entry__error-list', text: /Item 1: Select a valid sample type/
    assert_select '.sample-entry__error-list', text: /Item 2: Select a valid sample type/
  end

  test 'sample entry requires a description positive quantity and photo' do
    courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'REQUIRED-SAMPLES', courier_date: Date.current, number_of_items: 1)
    assert_no_difference('Item.count') do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { sample_type_id: @sample_type.id, description: '  ', number_of_samples: '' }
      } }
    end
    assert_response :unprocessable_entity
    assert_select '.sample-entry__error-list', text: /Item 1: Enter a description/
    assert_select '.sample-entry__error-list', text: /Item 1: Enter a whole number of at least 1/
    assert_select '.sample-entry__error-list', text: /Item 1: Add a photo/
    assert_select 'textarea[name=?][aria-invalid=true]', 'items[1][description]'
    assert_select 'input[name=?][aria-invalid=true]', 'items[1][number_of_samples]'
    assert_select 'input[name=?][aria-invalid=true]', 'items[1][item_image]'

    upload = fixture_file_upload(Rails.root.join('app/assets/images/ei_logo.jpg'), 'image/jpeg')
    assert_no_difference('Item.count') do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { sample_type_id: @sample_type.id, description: 'Sample', number_of_samples: '0', item_image: upload }
      } }
    end
    assert_response :unprocessable_entity
    assert_select '.sample-entry__error-list', text: /Item 1: Enter a whole number of at least 1/
  end

  test 'sample entry rejects non image uploads even when they claim to be photos' do
    courier = Courier.create!(buyer: @buyer, team: @team, airway_bill_number: 'BAD-PHOTO', courier_date: Date.current, number_of_items: 1)
    upload = fixture_file_upload(Rails.root.join('README.md'), 'image/jpeg')

    assert_no_difference('Item.count') do
      post save_items_buyer_courier_items_path(@buyer, courier), params: { items: {
        '1' => { sample_type_id: @sample_type.id, description: 'Keep this', number_of_samples: '1', item_image: upload }
      } }
    end
    assert_response :unprocessable_entity
    assert_select '.sample-entry__error-list', text: /Item 1: Choose a JPG, PNG, GIF, or WebP image/
    assert_select 'input[name=?][aria-invalid=true]', 'items[1][item_image]'
    assert_select 'textarea[name=?]', 'items[1][description]', text: 'Keep this'
  end
end
