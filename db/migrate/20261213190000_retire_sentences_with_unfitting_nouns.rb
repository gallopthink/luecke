# "Während schnellen Internets bleibt das Büro geöffnet", "Abseits kalten Wassers bleibt viel zu tun": the mass-noun frames carried one
# catch-all noun list (Wissen, Internet, Wasser, Eis, Obst, Wetter, Personal) whatever the sentence said (owner, 2026-12-13: "why can't
# you figure out sensible sentences once and for all?"). Every mass frame's nouns were checked against its sentence; frames no noun fits
# were removed. The sentences made from a frame with a noun it no longer allows, or from a removed frame, are retired.
class RetireSentencesWithUnfittingNouns < ActiveRecord::Migration[8.1]
  # read one by one with the frames' nouns already right, still odd ("Beim Bau entsteht große Hitze", "Seit hohem Stress ist die Laune
  # schlecht", "Wir schützen saubere Umwelt gemeinsam", "Mithilfe schnellen Internets lässt sich der Verbrauch senken" ...)
  ODD = %w[ex_ZZK1BFM6XRTXCK4N ex_712TZRYK07T1FDW6 ex_6V8MP8BC58DE56QK ex_KW8G5PEM6GHR8YNW ex_BQAE9PFRBG7BN7VP ex_KT84CKVD0P0ZWJYE
           ex_MCZ17PT81N15G2BX ex_550ATYQN8991WEJR ex_7HVZ3YA9VBGMWC7H ex_8ZVKBF31E6GXN05A ex_0WEARJC8030BG2W5 ex_X6NFFYY3XZ506QBT].freeze

  def up
    frames = Grammar::Registry.current.frames
    ids = []
    Exercise.where(status: %w[active candidate]).where("frame_id LIKE ?", "%.mass.%").where.not(source: "seed").find_each do |ex|
      frame = (frames.find(ex.frame_id) rescue nil)
      if frame.nil?
        ids << ex.id
        next
      end
      before, after = frame.text.split("___", 2).map(&:strip)
      next unless ex.sentence_before.to_s.strip == before && ex.sentence_after.to_s.strip == after

      nouns = Array(frame.gap.to_h["nouns"])
      noun = Array(ex.token_info).find { |t| t["role"] == "noun" }&.dig("lemma")
      ids << ex.id if noun && nouns.any? && !nouns.include?(noun)
    end
    ids += Exercise.where(public_id: ODD).pluck(:id)
    Exercise.where(id: ids).update_all(status: "retired", retired_at: Time.current)
    say "retired #{ids.size}"
  end

  def down; end
end
