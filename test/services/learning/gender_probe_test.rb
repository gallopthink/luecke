require "test_helper"

# "diese Chef": feminine, or "dieser" with its ending dropped? One gender card settles it (Learning::GenderProbe).
class Learning::GenderProbeTest < ActiveSupport::TestCase
  setup { @user = User.create!(kind: "guest", last_seen_at: Time.current) }

  test "one gender card for the noun, and only one waiting at a time" do
    probe = Learning::GenderProbe.create!(@user, "Chef")
    assert_equal 1, probe.size
    assert_equal "Chef", probe.cards.first["lemma"]
    assert_equal "gender", probe.cards.first["format"]
    assert_nil Learning::GenderProbe.create!(@user, "Tisch"), "a second probe waits for the first"
    assert_equal probe, Learning::GenderProbe.pending(@user)
  end

  test "a noun without a gender card gets no probe" do
    assert_nil Learning::GenderProbe.create!(@user, "Xyzzyquatsch")
  end

  test "a probe is not a drill between rounds: it neither counts as one in a row nor opens on the next practice" do
    Learning::GenderProbe.create!(@user, "Chef")
    assert_nil Learning::WordDrillPlay.next_for(@user)&.then { |d| d if Learning::GenderProbe.probe?(d) }
  end
end
