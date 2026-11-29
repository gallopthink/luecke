# Table `word_stats`: one row per learner and word (lemma). Rules live in Learning::WordMemory, the writing in Learning::WordTracker.
class WordStat < ApplicationRecord
  belongs_to :user

  validates :lemma, presence: true
end
