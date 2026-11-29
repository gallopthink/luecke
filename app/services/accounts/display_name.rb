module Accounts
  # Display names (A-11, docs/02-architecture.md ADR-4): optional, but required for leaderboards.
  # 2..20 chars after NFKC, unique case-insensitively through `display_name_key`, blocklist, no URLs/emails.
  class DisplayName
    MIN = 2
    MAX = 20
    ALLOWED = /\A[\p{L}\p{N}][\p{L}\p{N} ._'-]*\z/
    LINKISH = %r{@|://|\bwww\.|\b[\p{L}\p{N}-]+\.(?:com|de|org|net|io|eu|info|at|ch|me|xyz|app)\b}i
    BLOCKLIST_PATH = Rails.root.join("data/grammar/blocklist_de.txt")

    Checked = Data.define(:name, :key, :codes) do
      def valid? = codes.empty?
    end

    class << self
      def normalize(raw) = raw.to_s.unicode_normalize(:nfkc).gsub(/\s+/, " ").strip

      # Uniqueness key: NFKC + downcase + umlaut/ss folding.
      def key_for(name)
        normalize(name).downcase.gsub("ä", "ae").gsub("ö", "oe").gsub("ü", "ue").gsub("ß", "ss")
      end

      # Returns Checked (never raises). `user` is the one being renamed (its own key may stay).
      def check(raw, user: nil)
        name = normalize(raw)
        codes = []
        codes << "length" unless name.length.between?(MIN, MAX)
        codes << "not_allowed" if name.present? && (name !~ ALLOWED || name =~ LINKISH || blocked?(name))
        key = key_for(name)
        codes << "taken" if codes.empty? && taken?(key, user)
        Checked.new(name: name, key: key, codes: codes)
      end

      # Sets (or changes) the name of an existing user.
      def set(user, raw)
        raise AppError.new("name_locked") if user.name_locked?

        checked = check(raw, user: user)
        raise validation_error(checked.codes) unless checked.valid?

        user.update!(display_name: checked.name, display_name_key: checked.key)
        Leaderboards::Query.invalidate!
        user
      rescue ActiveRecord::RecordNotUnique
        raise validation_error([ "taken" ])
      end

      def validation_error(codes)
        fields = { display_name: codes.map { |c| I18n.t("errors.display_name.#{c}") } }
        AppError.validation(fields, codes: { display_name: codes })
      end

      private

      def taken?(key, user)
        scope = User.where(display_name_key: key)
        scope = scope.where.not(id: user.id) if user&.persisted?
        scope.exists?
      end

      # Normalisation and matching rules: docs/data-formats.md (blocklist_de.txt entry).
      def blocked?(name)
        flat = fold_for_blocklist(name)
        words = name.split(/[^\p{L}\p{N}]+/).map { |w| fold_for_blocklist(w) }.reject(&:empty?)
        entries.any? do |entry|
          if entry.start_with?("=")
            term = entry.delete_prefix("=")
            flat == term || words.include?(term)
          else
            flat.include?(entry)
          end
        end
      end

      def fold_for_blocklist(text)
        text.downcase.tr("äöü", "aou").gsub("ß", "ss").tr("013457", "oieast").gsub(/[^a-z]/, "")
      end

      def entries
        @entries ||= load_entries
      end

      def load_entries
        return [] unless BLOCKLIST_PATH.exist?

        BLOCKLIST_PATH.each_line.map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
      end
    end
  end
end
