module Content
  module Validators
    # 5. Blocklist and sensitive content.
    class Profanity
      NAME = "profanity".freeze

      def call(c, ctx)
        text = c.sentence_with(c.claimed_answers.first.to_s)
        term = ctx.registry.topics.blocked_term?(text)
        return Validators.fail!(NAME, "blocked_term", term: term) if term
        # what a whole people or religious group is like (owner, 2026-12-18)
        group = Content::Stereotype.match(text)
        return Validators.fail!(NAME, "stereotype", term: group) if group

        Validators.pass(NAME)
      end
    end
  end
end
