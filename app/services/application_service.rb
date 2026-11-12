# Base for single-purpose service objects: `Foo.call(...)` builds and runs one. A block goes to
# `call` (e.g. Ai::Answer yields the text as it streams).
class ApplicationService
  def self.call(*args, **options, &block) = new(*args, **options).call(&block)
end
