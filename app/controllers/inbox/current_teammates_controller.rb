module Inbox
  # The header's "You are" switcher: which teammate is acting, until there's a login.
  class CurrentTeammatesController < BaseController
    def update
      teammate = Teammate.find(params[:teammate_id])
      cookies.signed.permanent[:teammate_id] = teammate.id
      redirect_back_or_to inbox_root_path, notice: "You're now #{teammate.name}.", status: :see_other
    end
  end
end
