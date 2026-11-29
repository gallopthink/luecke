# Table `word_drills`: a round of single-word cards about the n-Deklination (docs: Learning::WordDrillPlay). `cards` is a JSON array.
class WordDrill < ApplicationRecord
  include PublicId
  public_id_prefix "wdr"

  belongs_to :user

  enum :status, { in_progress: "in_progress", completed: "completed" }, default: "in_progress", validate: true

  validates :size, numericality: { greater_than: 0 }
end
