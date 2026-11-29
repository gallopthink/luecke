# One visible sentence, one answer (QA D-5): a digest of "before ___ after" lets the pool refuse a second gap answer for the same text.
class AddTextDigestToExercises < ActiveRecord::Migration[8.1]
  def up
    add_column :exercises, :text_digest, :string, limit: 64
    add_index :exercises, :text_digest

    # Self-contained backfill (same canonical form as Content::TextNormalizer.digest_text, without depending on app code).
    fold = ->(s) { s.to_s.unicode_normalize(:nfc).downcase.gsub("ä", "ae").gsub("ö", "oe").gsub("ü", "ue").gsub("ß", "ss") }
    canon = ->(*parts) { fold.call(parts.join(" ")).gsub(/[[:space:]]+/, " ").gsub(/\s+([.,!?;:])/, '\1').strip }
    select_rows("SELECT id, sentence_before, sentence_after FROM exercises").each do |id, before, after|
      execute("UPDATE exercises SET text_digest = #{quote(Digest::SHA256.hexdigest(canon.call(before, '___', after)))} WHERE id = #{id.to_i}")
    end
  end

  def down
    remove_index :exercises, :text_digest
    remove_column :exercises, :text_digest
  end
end
