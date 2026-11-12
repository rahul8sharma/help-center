class CreateRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :key, null: false

      t.timestamps
    end
    add_index :roles, [ :project_id, :key ], unique: true
    add_index :roles, "project_id, lower(name)", unique: true, name: "index_roles_on_project_id_and_lower_name"
  end
end
