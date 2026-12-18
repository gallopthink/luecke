# One-off for the owner's account (2026-12-18): a misclicked "wir" on a quiz card put the word back into repetition. Restore its word
# memory to what it was before (29 answers, never wrong, next due in January), so it is no longer repeated.
class UndoMisclickedWir < ActiveRecord::Migration[8.1]
  def up
    user = User.order(:id).first or return
    ws = WordStat.find_by(user_id: user.id, lemma: "wir", kind: "word") or return
    return if ws.last_result != false

    ws.update_columns(wrong: [ ws.wrong - 1, 0 ].max, streak: ws.attempts - [ ws.wrong - 1, 0 ].max, last_result: true,
                      last_correct_on: Date.current, ewma_error: 0.0, due_at: [ ws.due_at, Time.zone.parse("2027-01-13 23:00") ].compact.max,
                      updated_at: Time.current)
    say "wir restored: #{ws.reload.attributes.slice('attempts', 'wrong', 'streak', 'due_at')}"
  end

  def down; end
end
