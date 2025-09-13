class AddTimeoutableToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :timeout_in, :datetime
  end
end
