class AddOauthIndexToUsers < ActiveRecord::Migration[8.0]
  def change
    # Add composite index on provider and uid for OAuth lookups
    # This will significantly improve performance for OAuth authentication queries
    add_index :users, [ :provider, :uid ], unique: true, name: 'index_users_on_provider_uid'
  end
end
