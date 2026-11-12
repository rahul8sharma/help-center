class CreateTeammates < ActiveRecord::Migration[8.1]
  def change
    # The support team who answer chats in the Inbox. Not tied to a project: one inbox for all of them.
    # No login yet: the Inbox's "You are" switcher picks who is acting (see Inbox::BaseController).
    create_table :teammates do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.boolean :away, null: false, default: false
      t.datetime :last_active_at

      t.timestamps
    end
    add_index :teammates, :email, unique: true
    add_check_constraint :teammates, "char_length(name) BETWEEN 1 AND 80", name: "teammates_name_length"
    add_check_constraint :teammates, "email ~ '^[^@[:space:]]+@[^@[:space:]]+$'", name: "teammates_email_format"
  end
end
