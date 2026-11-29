module Grammar
  # Display-name blocklist (data/grammar/blocklist_de.txt). Entries are stored normalised; a leading `=` means
  # whole name or whole word only. Same matching rule as Accounts::DisplayName (kept in sync by a test).
  class Blocklist
    attr_reader :entries

    def self.load(dir: nil) = new(Data.lines("blocklist_de.txt", dir: dir))

    def initialize(lines)
      @entries = lines.map(&:downcase).uniq.freeze
    end

    def self.fold(text) = text.to_s.downcase.tr("äöü", "aou").gsub("ß", "ss").tr("013457", "oieast").gsub(/[^a-z]/, "")

    # -> the matching entry or nil
    def match(name)
      flat = self.class.fold(name)
      words = name.to_s.split(/[^\p{L}\p{N}]+/).map { |w| self.class.fold(w) }.reject(&:empty?)
      @entries.find do |entry|
        if entry.start_with?("=")
          term = entry.delete_prefix("=")
          flat == term || words.include?(term)
        else
          flat.include?(entry)
        end
      end
    end

    def blocked?(name) = !match(name).nil?
  end
end
