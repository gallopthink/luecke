# "Ein Glas kalten Wassers" (Genitiv after a measure word) is old-fashioned; everyday German says "ein Glas kaltes Wasser", so such a
# sentence marks the natural form wrong (owner, 2026-12-06: "why was this Genitiv? don't know this"). Content::Rechip retired them only
# under the genitive-attribute trigger; this retires every sentence whose gap is a Genitiv right after a measure word.
class RetireMeasureWordGenitives < ActiveRecord::Migration[8.1]
  def up
    Exercise.where(status: %w[active candidate]).where("CAST(token_info AS TEXT) LIKE ?", '%"case":"gen"%').find_each do |ex|
      next unless Content::GenitiveReason.measure?(Content::GenitiveReason.head_before(ex.sentence_before))

      ex.update_columns(status: "retired", retired_at: Time.current)
    end
  end

  def down; end
end
