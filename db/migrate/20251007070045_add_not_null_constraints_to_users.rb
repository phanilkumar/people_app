class AddNotNullConstraintsToUsers < ActiveRecord::Migration[8.0]
  def change
    # Add NOT NULL constraints for fields that are always required
    # These are "safe" because:
    # 1. Model validations already enforce presence on create
    # 2. All existing records already have these values
    # 3. No breaking changes to business logic
    
    # Name field: Required for all user registrations
    change_column_null :users, :name, false
    
    # Phone number field: Required for all users (OAuth and regular)
    change_column_null :users, :phone_number, false
  end
end
