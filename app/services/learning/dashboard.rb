module Learning
  # The learner's error and progress dashboard (/analyse): how the system reads every mistake and what it does with it, per element
  # (owner, 2026-12-13: "a dashboard where one can visualise the errors and progression on each element, so I can understand how the
  # system behaves"). Read-only; computed on the fly from attempts, rule-context evidence and word memory.
  #
  #   weeks      sentences and quiz cards per week: how many, how many right
  #   causes     wrong sentence answers by cause (Learning::ErrorCause) per week: what kind of mistake it was
  #   rules      every rule context practised: answers, right share, the last 8 results, weekly right share, the next review
  #   words      word memory per kind (gender, plural, verb, preposition, adjective, verb-final): in practice / learning / learned, the
  #              hardest items with their numbers and what the system will do next
  class Dashboard
    WEEKS = 8
    CAUSE_LIMIT = 300 # wrong sentence answers analysed (the most recent)

    KIND_ORDER = %w[gender plural prep verb adj vfinal word].freeze

    def self.call(user, at: Time.current) = new(user, at).call

    def initialize(user, at)
      @user = user
      @at = at
      @weeks = (0...WEEKS).map { |i| (at.to_date - i * 7).beginning_of_week }.reverse
    end

    def call
      { weeks: @weeks, activity: activity, causes: causes, rules: rules, words: words }
    end

    private

    def week_of(time) = time.to_date.beginning_of_week

    def since = @weeks.first.beginning_of_day

    # {week => {sentences:, sentences_right:, cards:, cards_right:}}
    def activity
      rows = Hash.new { |h, w| h[w] = { sentences: 0, sentences_right: 0, cards: 0, cards_right: 0 } }
      @user.attempts.where("answered_at >= ?", since).pluck(:answered_at, :correct).each do |t, ok|
        r = rows[week_of(t)]
        r[:sentences] += 1
        r[:sentences_right] += 1 if ok
      end
      @user.word_drills.where("started_at >= ?", since).find_each do |d|
        Array(d.cards).each do |c|
          next if c["result"].nil?

          r = rows[week_of(d.started_at)]
          r[:cards] += 1
          r[:cards_right] += 1 if c["result"]
        end
      end
      @weeks.to_h { |w| [ w, rows[w] ] }
    end

    # {cause => {week => count}}, the most frequent causes first
    def causes
      inflector = Grammar::Registry.current.inflector
      counts = Hash.new { |h, k| h[k] = Hash.new(0) }
      @user.attempts.where(correct: false).where("answered_at >= ?", since).includes(:exercise).order(answered_at: :desc).limit(CAUSE_LIMIT).each do |a|
        ex = a.exercise or next
        list = (ErrorCause.call(token_info: ex.token_info, raw_answer: a.raw_answer, inflector: inflector)[:causes] rescue [])
        list.map { |c| c[:cause] }.uniq.each { |c| counts[c.to_s][week_of(a.answered_at)] += 1 }
      end
      counts.sort_by { |_, by_week| -by_week.values.sum }.to_h
    end

    # One row per rule context the learner has answered.
    def rules
      masteries = @user.user_masteries.includes(:rule_context).to_a
      weekly = Hash.new { |h, k| h[k] = Hash.new { |hh, w| hh[w] = [ 0.0, 0.0 ] } }
      AttemptRuleContext.joins(:attempt).where(attempts: { user_id: @user.id }).where("attempts.answered_at >= ?", since)
                        .pluck(:rule_context_id, :correct, :weight, "attempts.answered_at").each do |rc, ok, wt, t|
        cell = weekly[rc][week_of(t)]
        cell[0] += wt.to_f * (ok ? 1 : 0)
        cell[1] += wt.to_f
      end
      masteries.filter_map do |m|
        rc = m.rule_context or next
        {
          code: rc.code, title: rc.title_de.presence || rc.code, attempts: m.n_attempts, correct: m.n_correct,
          share: m.n_attempts.positive? ? m.n_correct.fdiv(m.n_attempts) : nil, recent: m.recent_results.to_s,
          due_at: m.due_at, last_seen_at: m.last_seen_at,
          weekly: @weeks.map { |w| (c = weekly[rc.id][w]) && c[1].positive? ? c[0] / c[1] : nil }
        }
      end.sort_by { |r| [ r[:share] || 1, -r[:attempts] ] }
    end

    # {kind => {in_practice:, learning:, learned:, items: [...]}}
    def words
      WordStat.where(user_id: @user.id).group_by(&:kind).sort_by { |k, _| KIND_ORDER.index(k) || 99 }.to_h do |kind, stats|
        groups = stats.group_by { |s| state_of(s) }
        items = stats.select { |s| s.wrong.to_i.positive? }
                     .sort_by { |s| [ -WordDrillPlay.miss_risk(s), s.lemma ] }.first(15)
                     .map { |s| { lemma: s.lemma, label: label_for(kind, s.lemma), attempts: s.attempts, wrong: s.wrong, streak: s.streak,
                                  error: s.ewma_error, last_result: s.last_result, due_at: s.due_at, state: state_of(s) } }
        [ kind, { in_practice: groups["practice"]&.size.to_i, learning: groups["learning"]&.size.to_i, learned: groups["learned"]&.size.to_i,
                  total: stats.size, items: items } ]
      end
    end

    # practice: the quiz brings it (missed or due); learned: left the quiz; learning: everything in between
    def state_of(stat)
      return "learned" if WordMemory.learned?(stat) || WordDrillPlay.settled?(stat)
      return "practice" if WordDrillPlay.needed?(stat, @at)

      "learning"
    end

    # A readable name for a memory key: "ex:<id>:<slot>" -> the sentence's phrase, "q:akk" -> the quantifier rule, "vf:w1" -> the clause.
    def label_for(kind, lemma)
      case lemma.to_s
      when /\Aex:/ then (c = AdjCards.card_for(lemma)) ? c["full"] : lemma
      when /\Aq:(\w+)/ then "viele / einige + Adjektiv (#{I18n.t("ui.drill.adj.case.#{$1}", default: $1)} Plural)"
      when /\Avf:(\w+)/ then (i = VerbFinal.item($1)) ? "#{i["conj"]} … #{i["answer"]}" : lemma
      when /\Alevel:(\d)/ then "Satzbau Stufe #{$1}"
      else lemma
      end
    end
  end
end
