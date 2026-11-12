require "csv"

module Projects
  # The project's Activity page: every change to its content and settings, newest first
  # (AuditEvent), filterable by type, action and source, and downloadable as CSV.
  class AuditLogsController < BaseController
    PER_PAGE = 25
    CSV_COLUMNS = [ "Time (UTC)", "Name", "Email", "Source", "Action", "Type", "Record", "Changes" ].freeze

    def show
      events = filtered_events
      respond_to do |format|
        format.html do
          @pagination = Pagination.new(events, page: params[:page], per_page: PER_PAGE)
          @events = @pagination.records
        end
        format.csv { send_data to_csv(events), filename: "#{@project.slug}-activity-#{Date.current.iso8601}.csv", type: :csv }
      end
    end

    private

    def filtered_events
      events = @project.audit_events.newest_first
      events = events.where(auditable_type: params[:type]) if AuditEvent::TYPES.key?(params[:type])
      events = events.where(action: params[:event]) if AuditEvent.actions.key?(params[:event])
      events = events.where(source: params[:source]) if AuditEvent.sources.key?(params[:source])
      events
    end

    def to_csv(events)
      CSV.generate do |csv|
        csv << CSV_COLUMNS
        events.find_each(order: :desc) do |event|
          changes = event.changes_list.map { |field, before, after| event.created? ? "#{field}: #{after}" : "#{field}: #{before} -> #{after}" }
          csv << [ event.created_at.utc.iso8601, event.actor_name, event.actor_email, event.source, event.summary,
                   event.type_name, event.auditable_label, changes.join("; ") ].map { |cell| spreadsheet_safe(cell) }
        end
      end
    end

    # Spreadsheets run a cell that starts with = + - or @ as a formula; staff-entered text must stay text.
    def spreadsheet_safe(cell) = cell.to_s.start_with?("=", "+", "-", "@") ? "'#{cell}" : cell
  end
end
