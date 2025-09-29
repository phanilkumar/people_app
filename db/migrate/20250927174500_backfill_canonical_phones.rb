# frozen_string_literal: true

class BackfillCanonicalPhones < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def up
    execute <<~SQL
      UPDATE users
      SET phone_number = '+91' || RIGHT(REGEXP_REPLACE(phone_number, '\\D', '', 'g'), 10)
      WHERE phone_number IS NOT NULL AND phone_number <> ''
        AND phone_number !~ '^\\+91[6-9]\\d{9}$';
    SQL
  end

  def down
    # irreversible normalization
  end
end


