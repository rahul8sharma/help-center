module Api
  module V1
    # The project's popups: list, show, create, update (including `active` to switch one on or off)
    # and delete. `roles` are role keys; `body` is HTML (Action Text sanitizes it when shown).
    class PopupsController < BaseController
      ATTRIBUTES = %i[title body footer_text link_label link_url audience frequency max_views starts_at ends_at active].freeze

      before_action :set_popup, only: %i[show update destroy]

      def index
        popups = @project.popups.newest_first.includes(:roles, :rich_text_body)
        render_page(popups) { |popup| PopupSerializer.call(popup, views: views_of(popup)) }
      end

      def show
        render json: { data: PopupSerializer.call(@popup, views: views_of(@popup)) }
      end

      def create
        save(@project.popups.new, :created)
      end

      def update
        save(@popup, :ok)
      end

      def destroy
        @popup.destroy!
        head :no_content
      end

      private

      def set_popup
        @popup = @project.popups.find(params[:id])
      end

      # `update` assigns and saves in one transaction, so a rejected change leaves the roles as they were.
      def save(popup, status)
        attributes = popup_attributes
        keys = requested_role_keys
        roles = @project.roles.where(key: keys) if keys
        unknown = keys ? keys - roles.pluck(:key) : []

        if unknown.any?
          popup.errors.add(:roles, "include unknown keys: #{unknown.join(", ")}")
          render_invalid(popup)
        elsif popup.update(keys ? attributes.merge(roles: roles) : attributes)
          render json: { data: PopupSerializer.call(popup, views: views_of(popup)) }, status: status
        else
          render_invalid(popup)
        end
      end

      # Not params.expect: a change of roles alone ({ "popup": { "roles": [...] } }) permits no
      # attribute, which expect would reject as missing.
      def popup_attributes
        popup = params[:popup]
        raise ActionController::ParameterMissing, :popup unless popup.is_a?(ActionController::Parameters) && popup.present?

        popup.permit(*ATTRIBUTES)
      end

      # Role keys, sent as an array or a comma-separated string like everywhere else in the API;
      # nil when `roles` isn't sent, which leaves a popup's roles as they are.
      def requested_role_keys
        value = params[:popup][:roles]
        role_keys(value) unless value.nil?
      end

      def views_of(popup)
        people, views = popup.views.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(views_count), 0)"))
        { people: people, views: views }
      end
    end
  end
end
