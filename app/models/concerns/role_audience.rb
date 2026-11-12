# Who may see a record (Article, Popup): everyone, or only widget visitors with one of
# its roles. The including model declares `has_many :roles, through:` its join model, with
# `before_add: :remember_roles, before_remove: :remember_roles` so role changes reach the audit log.
module RoleAudience
  extend ActiveSupport::Concern

  included do
    enum :audience, { everyone: "everyone", restricted: "restricted" }, prefix: true, validate: true

    before_validation { self.roles = [] if audience_everyone? }

    validate :roles_chosen_from_project, if: :audience_restricted?
  end

  class_methods do
    # What a visitor with these role keys may see: everyone's records, plus those
    # shared with one of their roles.
    def visible_to(role_keys)
      join = reflect_on_association(:roles).through_reflection
      audience_everyone.or(where(id: join.klass.joins(:role).where(roles: { key: Array(role_keys) }).select(join.foreign_key)))
    end
  end

  private

  # The including model's `has_many :roles` calls this before each role is added or removed
  # (before_add/before_remove), so the audit log can show the roles before and after a save.
  def remember_roles(_role)
    @role_keys_before_change ||= roles.map(&:key).sort
  end

  def extra_audit_changes
    before = @role_keys_before_change or return {}
    @role_keys_before_change = nil
    after = roles.map(&:key).sort
    before == after ? {} : { "roles" => [ before, after ] }
  end

  def roles_chosen_from_project
    if roles.empty?
      errors.add(:roles, "must include at least one role, or show the #{model_name.human.downcase} to everyone")
    elsif roles.any? { |role| role.project_id != project_id }
      errors.add(:roles, "must belong to the same project")
    end
  end
end
