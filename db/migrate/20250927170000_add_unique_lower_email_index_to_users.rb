# frozen_string_literal: true

class AddUniqueLowerEmailIndexToUsers < ActiveRecord::Migration[8.0]
  def up
    # Remove existing unique index on email if present to avoid duplicate constraints
    remove_index :users, name: :index_users_on_email if index_exists?(:users, :email, name: :index_users_on_email)

    # Add a functional unique index on lower(email) for case-insensitive uniqueness
    add_index :users, "LOWER(email)", unique: true, name: :index_users_on_lower_email unless index_name_exists?(:users, :index_users_on_lower_email)
  end

  def down
    remove_index :users, name: :index_users_on_lower_email if index_name_exists?(:users, :index_users_on_lower_email)

    add_index :users, :email, unique: true unless index_exists?(:users, :email, unique: true)
  end
end
