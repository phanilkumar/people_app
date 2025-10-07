class UpdatePhoneNumberConstraint < ActiveRecord::Migration[8.0]
  def up
    # Remove the existing constraint
    execute <<~SQL
      ALTER TABLE users
      DROP CONSTRAINT IF EXISTS phone_number_format;
    SQL

    # Add the updated constraint that matches the model's normalize_phone_number behavior
    # The constraint should allow the formats that the model accepts before normalization
    execute <<~SQL
      ALTER TABLE users
      ADD CONSTRAINT phone_number_format
      CHECK (
        phone_number IS NULL OR
        phone_number ~ '^\\+91[6-9]\\d{9}$' OR
        phone_number ~ '^0[6-9]\\d{9}$' OR
        phone_number ~ '^[6-9]\\d{9}$'
      );
    SQL
  end

  def down
    # Remove the updated constraint
    execute <<~SQL
      ALTER TABLE users
      DROP CONSTRAINT IF EXISTS phone_number_format;
    SQL

    # Restore the original constraint
    execute <<~SQL
      ALTER TABLE users
      ADD CONSTRAINT phone_number_format
      CHECK (phone_number ~ '^\\+91[6-9]\\d{9}$' OR phone_number IS NULL);
    SQL
  end
end
