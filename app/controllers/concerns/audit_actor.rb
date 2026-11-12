# Credits the changes a staff request makes to the staff Actor in the audit log.
module AuditActor
  extend ActiveSupport::Concern

  included do
    before_action { Current.actor = Actor.staff }
  end
end
