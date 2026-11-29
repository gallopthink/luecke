module Reports
  # Shared input checks for both report kinds: category from the kind's enum, note up to 500 characters.
  module Input
    NOTE_MAX = 500

    module_function

    def validate!(kind:, category:, note:)
      allowed = kind.to_s == "name" ? ::ErrorReport::NAME_CATEGORIES : ::ErrorReport::SENTENCE_CATEGORIES
      fields = {}
      codes = {}
      unless allowed.include?(category.to_s)
        fields[:category] = [ I18n.t("errors.messages.inclusion") ]
        codes[:category] = [ "inclusion" ]
      end
      if note.to_s.length > NOTE_MAX
        fields[:note] = [ I18n.t("errors.messages.too_long", count: NOTE_MAX) ]
        codes[:note] = [ "too_long" ]
      end
      raise AppError.validation(fields, codes: codes) if fields.any?
    end
  end
end
