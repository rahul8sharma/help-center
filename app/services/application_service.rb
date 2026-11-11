# Base for single-purpose service objects: `Foo.call(...)` builds and runs one.
class ApplicationService
  def self.call(...) = new(...).call
end
