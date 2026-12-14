require 'aws-sdk-core'
require 'aws-sigv4'

class CourierMailer < ApplicationMailer
  def send_mail(courier)
    @courier = Courier.with_attached_airway_bill_image
                      .includes(:buyer, team: :team_members, items: [:sample_type, { item_image_attachment: :blob }])
                      .find(courier.id)
    mail_ids = @courier.team.team_members.pluck(:email)
    @items = @courier.items.sort_by { |item| item.serial_number.to_i }

    @items.each_with_index do |item, index|
      next unless item.item_image.attached?

      begin
        blob = item.item_image.blob
        filename = blob&.filename&.to_s || "item_#{index}"
        attachments["#{index}#{filename}"] = item.item_image.download
      rescue ActiveStorage::FileNotFoundError, Aws::Errors::MissingCredentialsError, Aws::Sigv4::Errors::MissingCredentialsError => error
        raise unless Rails.env.development?

        Rails.logger.warn "Skipping attachment for item #{item.id}: #{error.message}"
      end
    end

    attachments.inline['logo.png'] = File.binread(Rails.root.join('app/assets/images/ei_logo.jpg')) if @courier.buyer.is_eclat
    attachments["#{@courier.airway_bill_number}.pdf"] = WickedPdf.new.pdf_from_string(
      render_to_string(template: 'items/sample_photos', formats: [:pdf], locals: {items: @items}))
    mail(to: mail_ids, subject: "Courier sent on #{@courier.courier_date.strftime('%d-%m-%Y')} - #{@courier.team_name}")
    mail.delivery_method.settings.merge!(DynamicSmtpSettings.smtp_settings(@courier.buyer.email))
  end

end
