# frozen_string_literal: true

class AddPhoneNumberCheckConstraint < ActiveRecord::Migration[8.0]
  def up
    execute <<~SQL
      ALTER TABLE users
      ADD CONSTRAINT phone_number_format
      CHECK (phone_number ~ '^\\+91[6-9]\\d{9}$' OR phone_number IS NULL);
    SQL
  end

  def down
    execute <<~SQL
      ALTER TABLE users
      DROP CONSTRAINT IF EXISTS phone_number_format;
    SQL
  end
end


