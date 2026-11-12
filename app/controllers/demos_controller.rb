# A pretend host site that embeds the widget the way the portal will, so it can be
# tried on the app's own port. Routed only when config.x.demo_tools is on.
class DemosController < ApplicationController
  allow_unauthenticated_access
  layout "demo"

  def show
    @projects = Project.published.alphabetical
    @project = @projects.find_by(slug: params[:project]) || @projects.first
    @identity = identity if @project && params[:user_id].present?
  end

  private

  # Plays the host server's part: signing the user id is what makes a visitor "verified".
  def identity
    user_hash = Widget::VerifyIdentity.user_hash(project: @project, user_id: params[:user_id]) if params[:verified] == "1"
    { userId: params[:user_id], name: params[:name], email: params[:email], userHash: user_hash }.compact_blank
  end
end
