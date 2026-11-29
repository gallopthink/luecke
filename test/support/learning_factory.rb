# Builders for the adaptive-engine tests: synthetic catalogs/pools for the pure lib and real rows for the DB services.
module LearningFactory
  LEVELS = Learning::Catalog::LEVELS
  T0 = Time.utc(2026, 3, 2, 9, 0, 0)

  # Rows for Learning::Catalog.from_rows: `rules` is {rule_code => [cefr, count]}; RC codes are "<rule>.<n>".
  def catalog_rows(rules, topic: "dativ")
    pos = 0
    rules.flat_map do |rule, (cefr, count)|
      Array.new(count) do |i|
        { code: "#{rule}.#{i + 1}", rule_code: rule, parent_code: rule, topic: topic, cefr: cefr, position: (pos += 1), prerequisites: [],
          difficulty_weight: 1.0, title: "#{rule} #{i + 1}" }
      end
    end
  end

  def small_catalog
    Learning::Catalog.from_rows(catalog_rows({ "A.ONE" => [ "A1", 4 ], "A.TWO" => [ "A1", 3 ], "B.ONE" => [ "A2", 4 ], "C.ONE" => [ "B1", 4 ], "D.ONE" => [ "B2", 3 ] }))
  end

  # MemoryPool with `per_rc` candidates per RC over `frames` frames, tiers cycling 1..5, 6 domains, 3 registers.
  def memory_pool(catalog, per_rc: 40, frames: 12, lemmas: 25, seed: 1)
    rng = Random.new(seed)
    domains = %w[arbeit_team alltag reisen essen familie freizeit]
    registers = %w[informal neutral formal]
    cands = catalog.flat_map do |info|
      Array.new(per_rc) do |i|
        Learning::Candidate.build(id: "#{info.code}##{i}", primary_rc: info.code, frame_id: "#{info.code}.f#{i % frames}", tier: 1 + (i % 5),
                                  head_lemma: "n#{(i * 7 + rng.rand(3)) % lemmas}", domain: domains[rng.rand(domains.size)],
                                  register: registers[rng.rand(registers.size)], cefr: info.cefr, work: false)
      end
    end
    Learning::MemoryPool.new(cands)
  end

  def empty_state(catalog, now: T0, **over)
    Learning::LearnerState.new(**{ catalog: catalog, states: {}, level: nil, attempts_count: 0, results: [], served_ids: Set.new,
                                 recent_served: [], excluded_ids: Set.new, now: now }.merge(over))
  end

  def mastery_state(succ:, fail:, last_seen_at: T0, stability: 2.0, n: nil, tier: 1, recent: "", params: Learning::Params.default)
    Learning::Mastery::State.new(succ: succ.to_f, fail: fail.to_f, n: n || (succ + fail).round, n_correct: succ.round, stability: stability.to_f,
                                 last_seen_at: last_seen_at, due_at: Learning::Mastery.due_at_for(last_seen_at, stability, params),
                                 recent: recent, tier: tier, consecutive_correct: 0)
  end

  def served_for(candidate, rc_code, slot_kind: "drill")
    Learning::Served.new(exercise_id: candidate.id, rc_code: rc_code, frame_id: candidate.frame_id, head_lemma: candidate.head_lemma,
                         domain: candidate.domain, register: candidate.register, tier: candidate.tier, slot_kind: slot_kind)
  end

  # --- database rows -------------------------------------------------------------------------------------------

  # Deactivates the fixture rule-contexts so the DB selector only sees the rows a test creates.
  def isolate_rule_contexts!
    RuleContext.update_all(active: false)
    Learning::CatalogCache.reset!
  end

  def create_rc(code, cefr: "A1", rule: nil, topic: "dativ", parent: nil, prerequisites: [], position: nil)
    RuleContext.create!(code: code, rule_code: rule || code.split(".").first(2).join("."), grammar_topic: topic, cefr: cefr,
                        points_band: RuleContext.points_band_for(cefr), title_de: "Titel #{code}", parent_code: parent || (rule || code.split(".").first(2).join(".")),
                        prerequisites: prerequisites, position: position || (RuleContext.maximum(:position).to_i + 1), rulecard_id: code.split(".").first(2).join("."))
  end

  # `count` active exercises tagged with the RC (primary), over `frames` frames, tiers cycling 1..5.
  def create_exercises(rc, count: 20, frames: 8, prefix: nil, domains: %w[arbeit_team alltag reisen essen], registers: %w[informal neutral formal],
                       answers: nil, status: "active")
    prefix ||= rc.code.downcase
    Array.new(count) do |i|
      answer = answers || "dem Mann #{i}"
      ex = Exercise.create!(
        status: status, source: "mock", frame_id: "#{prefix}.f#{i % frames}", sentence_before: "Ich helfe #{i}", sentence_after: "heute.",
        chips: %w[der Mann], gap: { type: "np", case: "dat" }, answers: [ answer ], token_info: [ { role: "art" }, { role: "noun" } ],
        head_lemma: "lemma#{i % 17}", domain: domains[i % domains.size], register: registers[i % registers.size], cefr: rc.cefr,
        tier: 1 + (i % 5), primary_rule_context: rc, points_band: rc.points_band, normalized_digest: Digest::SHA256.hexdigest("#{rc.code}-#{prefix}-#{i}-#{answer}")
      )
      ExerciseRuleContext.create!(exercise: ex, rule_context: rc, role: "primary", slots: [ 0, 1 ])
      ex
    end
  end

  # Fake of the content engine: grades by exact comparison with the first answer; all tagged RCs get the same outcome.
  class FakeGrader
    attr_reader :calls

    def initialize(verdicts: {})
      @verdicts = verdicts
      @calls = []
    end

    def grade(exercise:, typed:)
      @calls << typed
      expected = exercise.answers.first
      verdict = @verdicts[typed] || (typed.strip == expected ? "correct" : "incorrect")
      codes = exercise.exercise_rule_contexts.includes(:rule_context).map { |e| e.rule_context.code }
      ok = verdict != "incorrect"
      outcomes = codes.map { |c| Learning::Attribution::Outcome.new(c, ok, 1.0) }
      Learning::Grading.build(verdict: verdict, outcomes: outcomes, normalized: typed.strip, matched_variant: expected,
                              diagnosis: { token_diff: [] })
    end
  end
end
