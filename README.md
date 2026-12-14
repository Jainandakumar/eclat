# Eclat Couriers

## Local setup

- Ruby 3.2.2
- MySQL-compatible database
- MySQL client headers (required to compile the `mysql2` gem)

Install dependencies and prepare the database:

```sh
bundle install
bin/rails db:prepare
```

Run the web process with:

```sh
bin/rails server
```

Emails enqueued with `deliver_later` run through Rails' in-process Active Job
adapter. No separate worker process is required.

## Tests

```sh
bin/rails test
bundle exec rspec
```

## Production configuration

The web service requires the following secrets in the Render Dashboard:

- `RAILS_MASTER_KEY`
- `SECRET_KEY_BASE`
- `SMTP_PASSWORD_MERCH`

Set `DATABASE_URL` to a MySQL connection URL to override the database settings.
If it is not set, the app uses the existing Render private MySQL service at
`eclat-couriers-0d01:3306` and the `eclat-couriers` database.

The application uses three Puma threads by default, configured with
`RAILS_MAX_THREADS`.

SMTP credentials are selected by the vendor email in
`DynamicSmtpSettings::EMAILS`. Add a new email and its corresponding Render
secret name there when another sender account is needed.

The restored production database may contain photo records stored in S3. To
view or generate PDFs with those legacy photos locally, start Rails with an IAM
credential that can read the bucket:

```sh
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_REGION=ap-south-1
export AWS_BUCKET=eclat-couriers
bin/rails server
```

Without those credentials, development shows an unavailable-image state and
omits legacy S3 attachments from locally generated emails and PDFs. New local
uploads continue to use `storage/`.

Rotate any credentials that were previously committed to the repository before
the next deploy. The blueprint now declares secrets with `sync: false`, so
Render preserves existing values for current services; add the rotated values
manually in each service's Environment settings.
