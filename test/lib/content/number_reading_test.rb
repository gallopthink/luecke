require "test_helper"

# AC-71 (docs/02-architecture.md 13.1): every seed and every frame admits exactly ONE number reading, unless the number is shown as a label
# under the gap (kind label, owner decision 2026-11-30): then the sentence only must not contradict it.
class ContentNumberReadingTest < Minitest::Test
  include GrammarSupport

  def cue = (@cue ||= Content::NumberCue.new(registry))

  def gender_for(gap)
    gap["number"] == "pl" ? "pl" : registry.lexicon.noun(gap["noun"]).gender
  end

  def test_every_np_seed_has_exactly_one_number_reading
    failures = []
    count = 0
    registry.seeds.all.each do |s|
      g = s.gap
      next if %w[verb order prep].include?(g["type"]) # the werden drill, word order and the preposition gaps have no number reading
      if g["type"] == "pron"
        failures << "#{s.id}: pronoun seed must use kind fixed" unless s.number_forced_by["kind"] == "fixed"
        next
      end
      count += 1
      gender = gender_for(g)
      if s.number_forced_by["kind"] == "label" # the number is shown under the gap: the sentence only must not contradict it
        failures << "#{s.id}: label #{g['number']} contradicted" unless cue.admits(s.sentence, case: g["case"], gender: gender).include?(g["number"])
        failures << "#{s.id}: forces != gap.number" unless s.number_forced_by["forces"] == g["number"]
        next
      end
      res = cue.check(s.sentence, case: g["case"], number: g["number"], gender: gender, declared: s.number_forced_by)
      failures << "#{s.id}: #{res.errors}" unless res.ok?
      other = g["number"] == "sg" ? "pl" : "sg"
      failures << "#{s.id}: alternative number #{other} also admitted" if res.admitted.include?(other)
      failures << "#{s.id}: forces != gap.number" unless s.number_forced_by["forces"] == g["number"]
    end
    assert_empty failures.first(10), "#{failures.size} seeds with an ambiguous or wrong number reading"
    assert_operator count, :>=, 500
  end

  def test_flipped_number_is_rejected_for_every_np_seed
    registry.seeds.all.each do |s|
      g = s.gap
      next unless g["type"] == "np"
      next if s.number_forced_by["kind"] == "label" # the label decides, the text may admit both

      other = g["number"] == "sg" ? "pl" : "sg"
      other_gender = other == "pl" ? "pl" : registry.lexicon.noun(g["noun"]).gender
      res = cue.check(s.sentence, case: g["case"], number: other, gender: other_gender)
      refute res.ok?, "#{s.id}: flipped reading #{other} must be rejected"
    end
  end

  # Frames with a label cue (the number is shown under the gap) only must not contradict it.
  def test_every_np_frame_forces_its_number_for_every_noun_gender
    failures = []
    registry.frames.all.select(&:np?).each do |f|
      gap = f.gap
      nouns = Grammar::GapEnumerator.frame_nouns(f, registry.lexicon)
      genders = gap["number"] == "pl" ? [ "pl" ] : nouns.map(&:gender).uniq
      cue_def = f.number_cue
      sentences = if cue_def["kind"] == "antecedent"
        tails = f.slots["tail"]
        genders.flat_map { |gn| Array(tails[gn]).map { |t| [ f.text.sub("{tail}", t), gn ] } }
      else
        genders.map { |gn| [ f.text, gn ] }
      end
      failures << "#{f.id}: no sentence for genders #{genders}" if sentences.empty?
      sentences.each do |sentence, gn|
        if cue_def["kind"] == "label"
          failures << "#{f.id} [#{gn}] #{sentence}: label contradicted" unless cue.admits(sentence, case: gap["case"], gender: gn).include?(gap["number"])
          next
        end
        res = cue.check(sentence, case: gap["case"], number: gap["number"], gender: gn)
        failures << "#{f.id} [#{gn}] #{sentence}: #{res.errors}" unless res.ok?
      end
    end
    assert_empty failures.first(10), "#{failures.size} frames without a single number reading"
  end
end
