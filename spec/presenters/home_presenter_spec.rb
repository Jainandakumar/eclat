require 'rails_helper'

RSpec.describe HomePresenter do
  it 'summarizes only the signed-in user’s accessible couriers and items' do
    user = User.create!(name: 'Summary user', email: 'summary@example.test', phone: '1234567890', password: 'password123', is_active: true, buyer_ids: [])
    buyer = Buyer.create!(name: 'Summary vendor', address: 'Test address')
    other_buyer = Buyer.create!(name: 'Other vendor', address: 'Test address')
    user.reload.update!(buyer_ids: [buyer.id])
    team = buyer.teams.create!(name: 'Summary team')
    other_team = other_buyer.teams.create!(name: 'Other team')
    sample_type = SampleType.create!(name: 'Summary sample')
    delivered = Courier.create!(buyer: buyer, team: team, airway_bill_number: 'SUMMARY-1', courier_date: Date.current, delivery_date: Date.current, number_of_items: 3)
    Courier.create!(buyer: buyer, team: team, airway_bill_number: 'SUMMARY-2', courier_date: Date.current, approved: true, number_of_items: 1)
    Courier.create!(buyer: other_buyer, team: other_team, airway_bill_number: 'SUMMARY-PRIVATE', courier_date: Date.current, number_of_items: 1)
    ['', 'Pending', 'Approved'].each do |status|
      Item.create!(courier: delivered, sample_type: sample_type, buyer_approved: status)
    end

    expect(described_class.new(user).summary).to eq(
      couriers_sent: 2,
      couriers_in_transit: 1,
      couriers_delivered: 1,
      items_sent: 3,
      items_delivered: 3,
      pending_comments: 1,
      pending_approval: 1,
      approved_items: 1
    )
  end
end
