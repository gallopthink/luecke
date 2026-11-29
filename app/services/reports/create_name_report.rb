module Reports
  # POST /users/{id}/report and the name variant of POST /fehler-meldungen: any user can report another user's display name
  # (AC-72). One report per reporter and name (repeats merge); the target must have a visible name; no self-reports.
  class CreateNameReport
    Result = Struct.new(:report, :created, keyword_init: true) do
      def created? = created
    end

    def self.call(**kw) = new(**kw).call

    def initialize(user:, target_public_id:, category:, note: nil)
      @user = user
      @target_public_id = target_public_id.to_s
      @category = category.to_s
      @note = note
    end

    def call
      target = ::User.find_by(public_id: @target_public_id)
      raise AppError.new("not_found") if target.nil? || target.display_name.blank? || target.merged_into_id
      raise AppError.validation({ user_id: [ I18n.t("errors.report.self") ] }, codes: { user_id: [ "self" ] }) if target.id == @user.id

      Input.validate!(kind: "name", category: @category, note: @note)
      existing = find_existing(target)
      return merge(existing) if existing

      report = ::ErrorReport.create!(kind: "name", reported_user: target, user: @user, category: @category, note: @note.presence, reporter_kind: @user.kind)
      Result.new(report: report, created: true)
    rescue ActiveRecord::RecordNotUnique
      merge(find_existing(target))
    end

    private

    def find_existing(target) = ::ErrorReport.find_by(kind: "name", reported_user_id: target.id, user_id: @user.id)

    def merge(existing)
      existing.update!(times_reported: existing.times_reported + 1)
      Result.new(report: existing, created: false)
    end
  end
end
