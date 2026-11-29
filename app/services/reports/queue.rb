module Reports
  # Admin queues: reported sentences (quarantined first, then the most reported) and reported display names.
  module Queue
    Entry = Struct.new(:exercise, :reports, keyword_init: true)
    NameEntry = Struct.new(:user, :reports, keyword_init: true)

    module_function

    def sentences(status: "open", limit: 50)
      all_sentences(status: status).first(limit)
    end

    def all_sentences(status: "open")
      reports = ::ErrorReport.where(kind: "sentence", status: status).includes(:exercise, :user).order(:created_at).to_a.group_by(&:exercise_id)
      entries = reports.map { |_id, rs| Entry.new(exercise: rs.first.exercise, reports: rs) }
      entries.sort_by { |e| [ e.exercise.status_flagged? ? 0 : 1, -e.reports.size, e.reports.first.created_at ] }
    end

    def names(status: "open", limit: 50)
      all_names(status: status).first(limit)
    end

    def all_names(status: "open")
      reports = ::ErrorReport.where(kind: "name", status: status).includes(:reported_user, :user).order(:created_at).to_a.group_by(&:reported_user_id)
      entries = reports.map { |_id, rs| NameEntry.new(user: rs.first.reported_user, reports: rs) }
      entries.sort_by { |e| [ -e.reports.size, e.reports.first.created_at ] }
    end

    # Offset cursor over the sorted entries: [entries, next_cursor|nil]. The cursor is opaque to clients.
    def page(kind:, status: "open", cursor: nil, limit: 25)
      offset = decode(cursor)
      list = kind.to_s == "name" ? all_names(status: status) : all_sentences(status: status)
      slice = list.slice(offset, limit) || []
      [ slice, offset + limit < list.size ? encode(offset + limit) : nil ]
    end

    def encode(offset) = Base64.urlsafe_encode64("o:#{offset}", padding: false)

    def decode(cursor)
      return 0 if cursor.blank?

      Integer(Base64.urlsafe_decode64(cursor.to_s).delete_prefix("o:"), 10).clamp(0, 1_000_000)
    rescue ArgumentError
      raise AppError.validation({ cursor: [ I18n.t("errors.messages.invalid") ] }, codes: { cursor: [ "invalid" ] })
    end
  end
end
