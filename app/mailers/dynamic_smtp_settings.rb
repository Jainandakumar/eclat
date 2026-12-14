class DynamicSmtpSettings

  EMAILS = {
    'merch@banumathiexports.com' => {
      password_env: 'SMTP_PASSWORD_MERCH'
    }
  }.freeze

  def self.smtp_settings(email)
    account = EMAILS.fetch(email.to_s.downcase) do
      raise KeyError, "SMTP credentials are not configured for #{email.inspect}"
    end

    {
      address:              'smtp.gmail.com',
      port:                 '587',
      domain:               'gmail.com',
      user_name:            email,
      password:             ENV.fetch(account.fetch(:password_env)),
      authentication:       'plain',
      enable_starttls_auto: true
    }
  end

end
