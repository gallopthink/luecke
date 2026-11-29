module Content
  # Newest-first generation runs with an opaque id cursor (admin runs page and GET /admin/generation_runs).
  module RunsPage
    module_function

    def call(cursor: nil, limit: 25)
      before_id = decode(cursor)
      scope = ::GenerationRun.includes(:rule_context).order(id: :desc)
      scope = scope.where("generation_runs.id < ?", before_id) if before_id
      rows = scope.limit(limit + 1).to_a
      more = rows.size > limit
      rows = rows.first(limit)
      [ rows, more ? Base64.urlsafe_encode64("id:#{rows.last.id}", padding: false) : nil ]
    end

    def decode(cursor)
      return nil if cursor.blank?

      Integer(Base64.urlsafe_decode64(cursor.to_s).delete_prefix("id:"), 10)
    rescue ArgumentError
      raise AppError.validation({ cursor: [ I18n.t("errors.messages.invalid") ] }, codes: { cursor: [ "invalid" ] })
    end
  end
end
