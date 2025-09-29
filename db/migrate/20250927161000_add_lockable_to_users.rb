# frozen_string_literal: true

class AddLockableToUsers < ActiveRecord::Migration[8.0]
  def change
    unless column_exists?(:users, :failed_attempts)
      add_column :users, :failed_attempts, :integer, null: false, default: 0
    end

    unless column_exists?(:users, :unlock_token)
      add_column :users, :unlock_token, :string
    end

    unless column_exists?(:users, :locked_at)
      add_column :users, :locked_at, :datetime
    end

    unless index_exists?(:users, :unlock_token, unique: true)
      add_index :users, :unlock_token, unique: true
    end
  end
end
