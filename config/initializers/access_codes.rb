# frozen_string_literal: true

$codes = []
begin
  if ActiveRecord::Base.connection.data_source_exists? 'users'
    $codes = ActiveRecord::Base.connection
                               .execute('SELECT code FROM users')
                               .map { |user| user['code'] }
  end
rescue ActiveRecord::NoDatabaseError
  # db:create loads the app before the database exists (Rails 5.2+)
end
