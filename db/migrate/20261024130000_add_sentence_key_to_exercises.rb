# The same real sentence can be cut into different exercises ("Wir ___ uns, ..." and "Wir beeilen ___, ..."). The no-repeat window must treat them as one
# sentence for the learner, so the key is a digest of the FILLED sentence (first answer in the gap), not of the text with the gap marker.
class AddSentenceKeyToExercises < ActiveRecord::Migration[8.1]
  def up
    add_column :exercises, :sentence_key, :string, limit: 64
    add_index :exercises, :sentence_key

    fold = ->(s) { s.to_s.unicode_normalize(:nfc).downcase.gsub("ä", "ae").gsub("ö", "oe").gsub("ü", "ue").gsub("ß", "ss") }
    canon = ->(*parts) { fold.call(parts.join(" ")).gsub(/[[:space:]]+/, " ").gsub(/\s+([.,!?;:])/, '\1').strip }
    select_rows("SELECT id, sentence_before, sentence_after, answers FROM exercises").each_slice(2000) do |slice|
      slice.each do |id, before, after, answers|
        first = (answers.is_a?(String) ? JSON.parse(answers) : Array(answers)).first.to_s
        next if first.empty?

        execute("UPDATE exercises SET sentence_key = #{quote(Digest::SHA256.hexdigest(canon.call(before, first, after)))} WHERE id = #{id.to_i}")
      end
    end
  end

  def down
    remove_index :exercises, :sentence_key
    remove_column :exercises, :sentence_key
  end
end
