require "test_helper"

class CelebrationTest < Minitest::Test
  C = Learning::Celebration

  def test_the_big_celebration_needs_at_least_ten_answers_all_right
    assert C.perfect?(10, 10)
    assert C.perfect?(12, 12)
    refute C.perfect?(3, 3), "3 out of 3 is not worth the big celebration"
    refute C.perfect?(9, 9)
    refute C.perfect?(9, 10)
  end
end
