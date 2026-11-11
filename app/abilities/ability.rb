# Staff permissions. Public help-center and widget pages are anonymous and
# only ever read published content, so they don't go through this class.
class Ability
  include CanCan::Ability

  def initialize(user)
    return unless user

    if user.admin?
      can :manage, :all
    else
      can :read, Project
      can :manage, [ Collection, Article ]
      can :read, [ SearchQuery, ArticleFeedback, ContactRequest, Conversation ]
      can [ :read, :update ], User, id: user.id
    end
  end
end
