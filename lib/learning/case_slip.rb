module Learning
  # Was a wrong answer a CASE mistake? Only those say anything about the verb or preposition that governs the case. "mit einfachen Wörter"
  # (the Dativ is right, the plural -n is missing), "diesen Arbeit" (a gender slip) or "Wegen des schönes Wetters" (the article carries the
  # Genitiv, only the adjective ending is off) are not: half of the owner's wrong answers on verb / preposition sentences were of that kind
  # and still counted against the verb (owner, 2026-12-05: "hunt for other such mistakes").
  #
  # Reads the stored diagnosis (Content::Diagnosis: errors with role and kind, token_diff per slot). An error is a case error when its kind
  # names the case ("case", "case_and_gn") on the article or pronoun, or on an adjective while no article of the answer was right.
  # Without a diagnosis the answer counts as a case mistake, as before.
  module CaseSlip
    module_function

    # With the typed answer and an inflector, the cause matrix decides (Learning::ErrorCause: :case or :case_and_gender); the stored
    # diagnosis is the fallback for callers that have neither.
    def case_error?(diagnosis, token_info, raw_answer: nil, inflector: nil)
      if raw_answer && inflector
        r = ErrorCause.call(token_info: token_info, raw_answer: raw_answer, inflector: inflector)
        return r[:causes].any? { |c| c[:cause] == :word_count } || ErrorCause.memory(r)[:case]
      end

      d = diagnosis.is_a?(String) ? (JSON.parse(diagnosis) rescue nil) : diagnosis
      return true unless d.respond_to?(:to_h)

      d = d.to_h.deep_stringify_keys
      errors = Array(d["errors"])
      return true if errors.empty?

      roles = Array(token_info).map { |t| t.to_h.transform_keys(&:to_s)["role"].to_s }
      diff = Array(d["token_diff"])
      article_right = roles.each_index.any? { |i| %w[det pron].include?(roles[i]) && diff[i].respond_to?(:[]) && diff[i]["ok"] }
      errors.any? do |e|
        next false unless e["kind"].to_s.start_with?("case")

        %w[det pron].include?(e["role"].to_s) || (e["role"].to_s == "adj" && !article_right)
      end
    end
  end
end
