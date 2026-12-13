# "Wegen schönen Wetters musste das Fest ausfallen": the generator put any weather adjective into sentences that name a trouble (owner,
# 2026-12-13: "makes no sense"). Frames now carry adj_tone (Content::Generators::Mock); the sentences already made against it are retired:
# a cheerful adjective in a trouble frame, a trouble adjective in a liked-thing frame, and two odd ones found with them.
class RetireAdjectivesAgainstTheSentence < ActiveRecord::Migration[8.1]
  ODD = %w[ex_22J03C7T9RH1YE8B ex_MYFXGE6TAP5P9R8A].freeze # "Wegen des Streiks fällt ein neues Auto aus", "unsere neuen Autos kommen zu spät"

  def up
    frames = Grammar::Registry.current.frames
    neg = Content::Plausibility::NEGATIVE_TONE
    ids = []
    Exercise.where.not(status: "retired").where.not(frame_id: nil).find_each do |ex|
      frame = frames.find(ex.frame_id) rescue nil
      tone = frame&.gap.to_h["adj_tone"] or next
      before, after = frame.text.split("___", 2).map(&:strip)
      next unless ex.sentence_before.to_s.strip == before && ex.sentence_after.to_s.strip == after # made from this very text
      adjs = Array(ex.token_info).select { |t| t["role"] == "adj" }.map { |t| t["lemma"] }
      next if adjs.empty?

      bad = tone == "negative" ? adjs.any? { |a| !neg.include?(a) } : adjs.any? { |a| Content::Plausibility::UNPLEASANT.include?(a) }
      ids << ex.id if bad
    end
    ids += Exercise.where(public_id: ODD).pluck(:id)
    Exercise.where(id: ids).update_all(status: "retired", retired_at: Time.current)
    say "retired #{ids.size}"
  end

  def down; end
end
