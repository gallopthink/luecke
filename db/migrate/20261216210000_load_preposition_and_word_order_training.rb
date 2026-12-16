# Choosing the preposition (new topic "Präpositionen", 8 rule-contexts, 154 sentences) and six more word-order rule-contexts (120 sentences):
# the rule-contexts and the seed sentences are loaded into the database (owner, 2026-12-16: "drill more sentence structure and selecting
# the correct preposition for context").
class LoadPrepositionAndWordOrderTraining < ActiveRecord::Migration[8.1]
  def up
    Grammar::Registry.reload! # the server may still hold the registry from before the new files
    Content::RuleContextSync.call
    result = Content::SeedLoader.load!
    say "seeds: #{result.to_h}"
  end

  def down; end
end
