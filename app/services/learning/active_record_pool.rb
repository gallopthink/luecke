module Learning
  # PoolPort over the `exercises` table: servable (status active) exercises tagged with a rule-context.
  # Two queries per rule-context, no JSON columns loaded. The content pipeline owns writes (Content::Pool).
  class ActiveRecordPool
    include PoolPort

    COLUMNS = %i[id primary_rule_context_id frame_id head_lemma domain register tier cefr served_count reports_count sentence_before sentence_after sentence_key trigger_key].freeze

    # Candidate lists are cached per process for CACHE_TTL seconds (10 minutes): with thousands of items per rule-context (corpus import) building them for the
    # target and its six neighbours on every "next question" took seconds. served_count/reports_count may be up to ten minutes old, which the
    # selector tolerates. Tests and `replenish` bypass/clear the cache.
    CACHE_TTL = 600
    CACHE = Concurrent::Map.new

    def self.clear_cache! = CACHE.clear

    def candidates(rc_code)
      return load_candidates(rc_code) if Rails.env.test?

      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      hit = CACHE[rc_code]
      return hit[1] if hit && now - hit[0] < CACHE_TTL

      list = load_candidates(rc_code)
      CACHE[rc_code] = [ now, list ]
      list
    end

    def load_candidates(rc_code)
      rc_id = rc_ids[rc_code] or return []
      candidates_from(Exercise.servable.where(id: ExerciseRuleContext.where(rule_context_id: rc_id).select(:exercise_id)))
    end

    # Servable exercises of one verb / preposition ("verb:helfen"), any rule-context: the learner's focus words (Learning::TriggerPicker).
    def trigger_candidates(trigger_key)
      return candidates_from(Exercise.servable.where(trigger_key: trigger_key)) if Rails.env.test?

      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      hit = CACHE["trigger:#{trigger_key}"]
      return hit[1] if hit && now - hit[0] < CACHE_TTL

      list = candidates_from(Exercise.servable.where(trigger_key: trigger_key))
      CACHE["trigger:#{trigger_key}"] = [ now, list ]
      list
    end

    def candidates_from(scope)
      rows = scope.pluck(*COLUMNS)
      return [] if rows.empty?

      tags = ExerciseRuleContext.where(exercise_id: rows.map(&:first)).pluck(:exercise_id, :rule_context_id)
                                .group_by(&:first).transform_values { |pairs| pairs.map { |(_, id)| rc_codes[id] }.compact }
      rows.map { |id, primary_id, frame, lemma, domain, register, tier, cefr, served, reports, before, after, key, trigger| build(id, primary_id, frame, lemma, domain, register, tier, cefr, served, reports, before, after, key, trigger, tags) }
    end

    # Number of servable exercises of the RC the learner has not been served yet (low-water check, AC-23).
    def unseen_supply(rc_code, served_ids)
      candidates(rc_code).count { |c| !served_ids.include?(c.id) }
    end

    # Makes at most one new exercise for the RC, synchronously, when the only available provider is the offline mock (development, demo,
    # MOCK_FALLBACK=true): the selector would otherwise have to repeat a frame or head lemma (D-4). With a Claude key or without any provider this is
    # a no-op, the supply fallback and the asynchronous top-up apply. Returns true when an exercise was added.
    REPLENISH_SPECS = 3
    PLENTY = 150 # active exercises per rule-context above which replenish is skipped
    REPLENISH_COOLDOWN = 60 # seconds a rule-context is left alone after an attempt that added nothing (frame quota, dedup)
    FAILED_AT = Concurrent::Map.new

    def replenish(rc_code, avoid_frames: [], avoid_lemmas: [])
      failed = FAILED_AT[rc_code]
      return false if failed && Process.clock_gettime(Process::CLOCK_MONOTONIC) - failed < REPLENISH_COOLDOWN

      top_up = Content::TopUp.new
      return false unless top_up.provider == :mock

      before = Exercise.status_active.where(primary_rule_context_id: rc_ids[rc_code]).count
      return false if before >= PLENTY # a deep pool (corpus import) does not need a synchronous top-up: it cost seconds per request and mostly added nothing
      specs = Content::SpecPlanner.new.for_rc(rc_code, specs: REPLENISH_SPECS, count: 1, seed: Zlib.crc32("#{rc_code}:#{before}"), avoid_frames: avoid_frames,
                                                       avoid_lemmas: avoid_lemmas, frame_driven: true)
      specs.each do |spec|
        top_up.run([ spec ], provider: :mock)
        if Exercise.status_active.where(primary_rule_context_id: rc_ids[rc_code]).count > before
          CACHE.delete(rc_code)
          return true
        end
      end
      FAILED_AT[rc_code] = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      false
    rescue StandardError => e
      Rails.logger.warn("replenish #{rc_code} failed: #{e.class}: #{e.message}")
      false
    end

    private

    def build(id, primary_id, frame, lemma, domain, register, tier, cefr, served, reports, before, after, key, trigger, tags)
      Candidate.new(id: id, rc_codes: tags.fetch(id, []), primary_rc: rc_codes[primary_id], frame_id: frame, head_lemma: lemma,
                    domain: domain, register: register, tier: tier, cefr: cefr, served_count: served, reports_count: reports,
                    work: domain.to_s.start_with?("arbeit"), text_key: TextKey.call(before, after), sentence_key: key, trigger_key: trigger)
    end

    def rc_ids = @rc_ids ||= RuleContext.pluck(:code, :id).to_h

    def rc_codes = @rc_codes ||= rc_ids.invert
  end
end
