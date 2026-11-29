# JSON shape of components/schemas/Feedback: the body stored with the attempt (Content::Exercises.feedback), completed with
# the live flags. Stored bodies are plain JSON (string keys); replays carry replayed: true.
class FeedbackPresenter
  def self.call(feedback, replayed: nil)
    body = (feedback || {}).deep_stringify_keys
    body["replayed"] = replayed unless replayed.nil?
    body
  end

  def self.for_result(result)
    call(result.feedback, replayed: result.replayed)
  end

  def self.for_item(item)
    attempt = item.attempt or return nil

    call(attempt.feedback, replayed: false)
  end
end
