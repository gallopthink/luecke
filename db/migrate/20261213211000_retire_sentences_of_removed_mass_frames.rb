# The second pass over the mass-noun frames (every frame keeps at least 5 fitting nouns; ten that could not were removed): sentences made
# from a removed frame or with a noun it no longer allows are retired, as in 20261213190000.
require_relative "20261213190000_retire_sentences_with_unfitting_nouns"

class RetireSentencesOfRemovedMassFrames < ActiveRecord::Migration[8.1]
  def up
    RetireSentencesWithUnfittingNouns.new.up
  end

  def down; end
end
