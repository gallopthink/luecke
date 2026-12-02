module Content
  # Recomputes the chips of every stored exercise from the Inflector (owner decision A-37: the determiner chip is the plain
  # nominative singular form of the noun's gender). Idempotent: rows whose chips already match are not touched. Chip orders
  # persisted on session items are renamed position-wise (old chip -> new chip) so a round in progress stays consistent.
  class Rechip
    Result = Struct.new(:checked, :updated, :session_items, :failed, :retired, :rebalanced, keyword_init: true) do
      def to_h = { checked: checked, updated: updated, session_items: session_items, failed: failed.size, retired: retired, rebalanced: rebalanced }
    end

    # rebalance: make room for never-used frames and refill (slow: off in tests unless asked for)
    def self.call(registry: Grammar::Registry.current, rebalance: !Rails.env.test?) = new(registry: registry, rebalance: rebalance).call

    def initialize(registry: Grammar::Registry.current, rebalance: false)
      @registry = registry
      @rebalance = rebalance
      @inflector = registry.inflector
    end

    def call
      result = Result.new(checked: 0, updated: 0, session_items: 0, failed: [], retired: 0, rebalanced: 0)
      Exercise.find_each do |ex|
        result.checked += 1
        fresh = begin
          @inflector.inflect(ex.gap, trap: false).chips
        rescue Grammar::InflectionError => e
          result.failed << { id: ex.id, reason: e.message }
          next
        end
        old = Array(ex.chips)
        next if old == fresh

        Exercise.transaction do
          ex.update_columns(chips: fresh)
          result.updated += 1
          result.session_items += rename_orders(ex, old, fresh)
        end
      end
      active = -> { Exercise.status_active.group(:primary_rule_context_id).count }
      before = active.call
      result.retired = Pool.retire_stale_mock! + Pool.retire_corpus_misreads! + Pool.retire_negated_adjectives! + Pool.retire_implausible_adjectives!
      rebalanced = @rebalance ? Pool.rebalance_frames! : []
      if @rebalance
        # rule-contexts that lost rows (retired above) or made room for new frames are refilled at once, from the current rules
        after = active.call
        dropped = RuleContext.where(id: before.select { |id, n| after.fetch(id, 0) < n }.keys).pluck(:code)
        refill = (dropped | rebalanced)
        MockFiller.new.call(rc_codes: refill) if refill.any?
      end
      result.rebalanced = rebalanced.size
      backfill_corpus_triggers
      refresh_relative_triggers
      refresh_prep_triggers
      refresh_um_zu_triggers
      refresh_genitive_texts

      result
    end

    private

    # Relative-clause trigger texts that were reworded (subject/object "des Verbs", dative verbs): stored rows follow the frames.
    RELATIVE_TRIGGERS = {
      "Das Relativpronomen ist im Relativsatz das Subjekt: Nominativ. Genus und Numerus kommen vom Bezugswort." =>
        "Das Relativpronomen ist im Relativsatz das Subjekt des Verbs: Nominativ, auch wenn das Verb sonst einen Dativ hat. Genus und Numerus kommen vom Bezugswort.",
      "Das Relativpronomen ist im Relativsatz das Objekt: Akkusativ. Genus und Numerus kommen vom Bezugswort." =>
        "Das Relativpronomen ist im Relativsatz das Objekt des Verbs: Akkusativ. Genus und Numerus kommen vom Bezugswort."
    }.freeze

    def refresh_relative_triggers
      RELATIVE_TRIGGERS.each { |old, fresh| Exercise.where(trigger_text_de: old).update_all(trigger_text_de: fresh) }
      # a relative frame can name the verb or preposition behind its case ("weil „raten“ den Dativ verlangt"): stored rows follow their frame
      @registry.frames.all.select { |f| f.trigger["id"] == "relativsatz" }.each do |frame|
        Exercise.where(frame_id: frame.id).where.not(trigger_text_de: frame.trigger["text_de"]).update_all(trigger_text_de: frame.trigger["text_de"])
      end
    end

    # "…, um [den Bus] zu kriegen": here "um … zu" introduces an infinitive, it is NOT the preposition. The imported corpus tagged these rows
    # "prep:um", so "Warum dieser Kasus?" said "„um“ verlangt den Akkusativ" when it is the verb of the infinitive that wants the object.
    UM_ZU_BEFORE = /(\A|,\s*)um\z/i

    def self.um_zu_verb(before, after)
      return nil unless before.to_s.strip.match?(UM_ZU_BEFORE)

      clause = after.to_s.split(/[,.;!?]/).first.to_s
      m = clause.match(/\bzu\s+(\p{L}+)\s*\z/) || clause.match(/\b(\p{L}{2,}?)zu(\p{L}*en)\s*\z/)
      return nil unless m

      m[2] ? "#{m[1]}#{m[2]}" : m[1]
    end

    def refresh_um_zu_triggers
      Exercise.where(trigger_key: "prep:um").find_each do |ex|
        verb = self.class.um_zu_verb(ex.sentence_before, ex.sentence_after) or next
        kase = ex.gap.is_a?(Hash) ? ex.gap["case"] : nil
        next unless kase == "akk"

        text = "„um … zu“ ist hier keine Präposition: Es leitet einen Infinitiv ein. Den Kasus bestimmt das Verb: „#{verb}“ hat ein Objekt im Akkusativ (wen oder was?)."
        ex.update_columns(trigger_key: "construction:um_zu", trigger_text_de: text)
      end
    end

    # Old genitive-attribute texts talked about "die Lücke" and asked "wessen" ("Die Lücke gehört zu „Tasse“ und sagt, wessen Tasse"):
    # rewritten with Content::GenitiveReason. A genitive after a measure word ("eine Tasse starken Kaffees") is retired: everyday German
    # says "eine Tasse starker Kaffee", so the exercise would mark the natural form wrong.
    def refresh_genitive_texts
      Exercise.where("trigger_text_de LIKE ?", "%Die Lücke%").find_each do |ex|
        ex.update_columns(trigger_text_de: GenitiveReason.text(GenitiveReason.head_before(ex.sentence_before)))
      end
      Exercise.where(trigger_key: "construction:genitivattribut", status: %w[active candidate]).find_each do |ex|
        ex.update_columns(status: "retired", retired_at: Time.current) if GenitiveReason.measure?(GenitiveReason.head_before(ex.sentence_before))
      end
    end

    # Stored rows follow the "Warum dieser Kasus?" text of their frame, whatever its kind (a fixed verb+preposition frame no longer shows the
    # Wo?/Wohin? rule; "Gib die Unterlagen bitte jemandem" names „geben“ instead of "Hier braucht man den Dativ").
    def refresh_prep_triggers
      @registry.frames.all.select { |f| f.trigger["text_de"].present? }.each do |frame|
        Exercise.where(frame_id: frame.id).where.not(trigger_text_de: frame.trigger["text_de"]).update_all(trigger_text_de: frame.trigger["text_de"])
      end
    end

    # Corpus rows imported before the construction texts existed get their "Warum dieser Kasus?" line, and every genitive attribute
    # (any source) still carrying the old jargon line ("Das Genitivattribut steht nach dem Nomen …") gets the one with its own noun.
    def backfill_corpus_triggers
      Exercise.where(trigger_key: "construction:genitivattribut").where("trigger_text_de LIKE 'Das Genitivattribut%'").find_each do |ex|
        text = Corpus::Importer.genitive_text(ex.sentence_before)
        ex.update_columns(trigger_text_de: text) if text
      end
      Exercise.where(source: "corpus", trigger_text_de: [ nil, "" ]).find_each do |ex|
        text = case ex.trigger_key.to_s
        when "construction:genitivattribut" then Corpus::Importer.genitive_text(ex.sentence_before)
        when "construction:subjekt" then Corpus::Importer::SUBJECT_TEXT
        end
        ex.update_columns(trigger_text_de: text) if text
      end
    end

    def rename_orders(exercise, old, fresh)
      return 0 unless old.size == fresh.size

      map = old.zip(fresh).reject { |a, b| a == b }.to_h
      count = 0
      exercise.session_items.find_each do |item|
        order = Array(item.chip_order)
        renamed = order.map { |c| map.fetch(c, c) }
        next if renamed == order

        item.update_columns(chip_order: renamed)
        count += 1
      end
      count
    end
  end
end
