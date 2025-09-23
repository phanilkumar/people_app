class AddUniqueIndexToUsersPhoneNumber < ActiveRecord::Migration[8.0]
  def change
    # Remove duplicate phone_numbers if any exist before adding unique index
    # Keep the earliest user and null out duplicates to avoid migration failure
    reversible do |dir|
      dir.up do
        execute <<-SQL
          WITH ranked AS (
            SELECT id, phone_number,
                   ROW_NUMBER() OVER (PARTITION BY phone_number ORDER BY id) AS rn
            FROM users
            WHERE phone_number IS NOT NULL AND phone_number <> ''
          )
          UPDATE users
          SET phone_number = NULL
          WHERE id IN (
            SELECT id FROM ranked WHERE rn > 1
          );
        SQL
      end
    end

    add_index :users, :phone_number, unique: true
  end
end
