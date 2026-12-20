# The retired "Was für ein schöner Tag!" preposition gaps come back as noun-phrase gaps (Content::Corpus::WasFuerImporter); the adjectives
# they use (herrlich, wundervoll, prachtvoll …) were added to the lexicon (owner, 2026-12-20: "update the grammar engine to know those").
class WasFuerExclamations < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    result = Content::Corpus::WasFuerImporter.new.import!
    say "was für: created #{result.created}, rejected #{result.rejected.to_h}"
  end

  def down; end
end
