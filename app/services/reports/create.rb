module Reports
  # POST /items/{id}/report (docs/02-architecture.md 13.3):
  #  1. the report row hides the sentence for the reporter at once (the selector excludes counted reports);
  #  2. 2 distinct reporters, or 1 registered reporter whose account is older than 24 hours, quarantine it for everyone (status flagged);
  #  3. the reporter's attempt keeps counting (nothing here touches attempts);
  #  4. at most `reports.daily_exclusion_cap` report-based exclusions per user per day (Europe/Berlin, Learning::Exclusions); more are
  #     stored with counted: false;
  #  5. a repeat by the same user merges (times_reported).
  class Create
    REGISTERED_MIN_AGE = 24.hours

    Result = Struct.new(:report, :created, :quarantined, :hidden_for_you, :exercise, keyword_init: true) do
      def created? = created
      def quarantined? = quarantined
      def hidden_for_you? = hidden_for_you
    end

    def self.call(**kw) = new(**kw).call

    def initialize(user:, exercise:, category:, note: nil, session_item: nil, now: Time.current, settings: Content::Settings.current)
      @user = user
      @exercise = exercise
      @category = category
      @note = note
      @session_item = session_item
      @now = now
      @settings = settings[:reports]
    end

    def call
      Input.validate!(kind: "sentence", category: @category, note: @note)
      ::ErrorReport.transaction do
        existing = find_existing
        return merge(existing) if existing

        report = ::ErrorReport.create!(kind: "sentence", exercise: @exercise, user: @user, session_item: @session_item, category: @category, note: @note.presence,
                                       reporter_kind: @user.kind, counted: under_cap?)
        quarantined = report.counted ? evaluate_quarantine : @exercise.status_flagged?
        ::Exercise.update_counters(@exercise.id, reports_count: 1) if report.counted
        Result.new(report: report, created: true, quarantined: quarantined, hidden_for_you: report.counted, exercise: @exercise)
      end
    rescue ActiveRecord::RecordNotUnique
      merge(find_existing)
    end

    private

    def find_existing = ::ErrorReport.find_by(kind: "sentence", exercise_id: @exercise.id, user_id: @user.id)

    def merge(existing)
      existing.update!(times_reported: existing.times_reported + 1)
      Result.new(report: existing, created: false, quarantined: @exercise.reload.status_flagged?, hidden_for_you: existing.counted, exercise: @exercise)
    end

    def under_cap? = !Learning::Exclusions.cap_reached?(@user, at: @now, cap: @settings[:daily_exclusion_cap].to_i)

    # Owner decision: one report quarantines alone only from a registered account older than 24 hours (a throw-away
    # sign-up must not be able to pull sentences out of the pool); younger accounts count like guests (2 distinct reporters).
    def established_registered?
      @user.kind == "registered" && (@user.registered_at || @user.created_at) <= @now - REGISTERED_MIN_AGE
    end

    def evaluate_quarantine
      return @exercise.status_flagged? unless @exercise.status_active? || @exercise.status_flagged?

      distinct = ::ErrorReport.where(exercise_id: @exercise.id, kind: "sentence", counted: true).distinct.count(:user_id)
      if @exercise.status_active? && (distinct >= @settings[:quarantine_distinct_users] || established_registered?)
        Content::Pool.flag!(@exercise, now: @now)
      end
      @exercise.status_flagged?
    end
  end
end
