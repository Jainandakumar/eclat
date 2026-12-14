require 'aws-sdk-core'
require 'aws-sigv4'

class SendReminderMailer < ApplicationMailer
  def send_mail team, items
    team = Team.includes(:buyer, :team_members).find(team.id)
    mail_ids = team.team_members.pluck(:email)
    @items = Item.where(id: items.map(&:id))
                 .includes(:sample_type, item_image_attachment: :blob, courier: :buyer)
                 .order(Arel.sql("CAST(items.serial_number AS UNSIGNED) ASC"))
    @buyer = team.buyer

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

    attachments.inline['logo.png'] = File.binread(Rails.root.join('app/assets/images/ei_logo.jpg')) if @buyer.is_eclat
    attachments['Pending items.pdf'] = WickedPdf.new.pdf_from_string(
      render_to_string(template: 'items/pending_items', formats: [:pdf], locals: {items: @items})
    )
    mail(to: mail_ids, subject: "PENDING APPROVALS as on #{Date.current.strftime('%d-%m-%Y')} - #{team.name}")
    mail.delivery_method.settings.merge!(DynamicSmtpSettings.smtp_settings(@buyer.email))
  end

end
