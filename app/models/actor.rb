# Who made a change, for the audit log (AuditEvent). There is no login yet, so every
# change in the staff area is credited to the one placeholder person below, as the user
# asked; once login exists, build the actor from the signed-in user instead.
Actor = Data.define(:name, :email, :source) do
  def self.staff = new(name: "Rahul Sharma", email: "rahul.sharma@saksoft.com", source: "staff")

  def self.api = new(name: "REST API", email: nil, source: "api")
end
