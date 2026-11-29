module Learning
  # Normalized sentence text with the gap marker, the identity of "the same sentence" for the no-repeat rule: the same
  # text with a different gap answer is the same sentence to the learner (D-3/D-5).
  module TextKey
    module_function

    def call(before, after) = "#{before.to_s.downcase.squish}___#{after.to_s.downcase.squish}"
  end
end
