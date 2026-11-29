module Reports
  # What a sentence report answers (schema ReportResult), shared by POST /items/{id}/report and POST /fehler-meldungen.
  # An unanswered item of a hidden sentence is swapped for another sentence of the same rule-context (AC-60).
  module Replacement
    module_function

    # SessionWithItem payload for the replacement item, or nil (answered item, report not counted, or no other sentence).
    def for(result, user:)
      return nil unless result.hidden_for_you?

      item = Learning::Exclusions.replace_unanswered!(user, result.exercise)
      item && SessionWithItemPresenter.call(item.learning_session.reload, item)
    rescue AppError => e
      raise unless e.code == "pool_empty"

      nil
    end

    def body(result, replacement)
      report = result.report
      { report: { id: report.public_id, category: report.category, status: report.status, times_reported: report.times_reported },
        message: I18n.t("api.messages.report_sentence"), replacement: replacement, hidden_for_you: result.hidden_for_you?,
        quarantined: result.quarantined? }
    end
  end
end
