require "test_helper"
require "ostruct"

# Sentence answers on a verb / preposition sentence feed that word's memory (owner, 2026-12-31: Akk/Dat of some verbs "don't stick").
class TrackCaseWordTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(public_id: SecureRandom.uuid, nickname: "tcw#{SecureRandom.hex(3)}") rescue User.first
    @ex = OpenStruct.new(trigger_key: "verb:begleiten", token_info: [], gap: {})
  end

  def run_with(correct:, case_error: true, ambiguous: false)
    Learning::CaseWords.stub(:find, true) do
      Learning::CaseSlip.stub(:case_error?, case_error) do
        Content::CaseEvidence.stub(:ambiguous?, ambiguous) do
          Learning::RecordAttempt.new.send(:track_case_word, @user, @ex, OpenStruct.new(correct: correct), "ihm", Time.current)
        end
      end
    end
    WordStat.find_by(user_id: @user.id, kind: "verb", lemma: "begleiten")
  end

  test "a case miss in a sentence counts against the verb" do
    stat = run_with(correct: false)
    assert_equal false, stat.last_result
    assert_equal 1, stat.wrong
  end

  test "a form slip (not the case) leaves the verb alone" do
    assert_nil run_with(correct: false, case_error: false)
  end

  test "a right answer that is right in another case too says nothing" do
    assert_nil run_with(correct: true, ambiguous: true)
  end
end
