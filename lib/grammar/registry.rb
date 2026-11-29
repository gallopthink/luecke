module Grammar
  # One place to get every loaded grammar file, plus the Inflector. Memoised per data directory;
  # `Grammar::Registry.reload!` drops the cache (development).
  class Registry
    attr_reader :dir, :taxonomy, :paradigms, :lexicon, :topics, :frames, :seeds, :rule_cards, :government, :number_cues, :plural_cue, :tails, :blocklist, :sem_classes

    class << self
      def current
        @mutex.synchronize { @current ||= new }
      end

      def reload!
        @mutex.synchronize { @current = nil }
        current
      end

      # Tests can swap in a registry built from another directory.
      def use(registry)
        @mutex.synchronize { @current = registry }
      end
    end
    @mutex = Mutex.new

    def initialize(dir: nil)
      @dir = dir || Data.dir
      @sem_classes = Data.lines("sem_classes.txt", dir: @dir).map { |l| l.split.first }
      @paradigms = Paradigms.load(dir: @dir)
      @lexicon = Lexicon.load(dir: @dir, sem_classes: @sem_classes)
      @taxonomy = Taxonomy.load(dir: @dir)
      @topics = Topics.load(dir: @dir)
      @frames = Frames.load(dir: @dir).attach(self)
      @seeds = SeedSentences.load(dir: @dir)
      @rule_cards = RuleCards.load(dir: @dir)
      @government = Government.load(dir: @dir, lexicon: @lexicon)
      @number_cues = NumberCues.load(dir: @dir)
      @plural_cue = PluralCue.load(dir: @dir)
      @tails = TailClauses.load(dir: @dir)
      @blocklist = Blocklist.load(dir: @dir)
      @mutex = Mutex.new
    end

    def inflector
      @mutex.synchronize { @inflector ||= Inflector.new(paradigms: @paradigms, lexicon: @lexicon, taxonomy: @taxonomy) }
    end

    def frame_coverage
      @frame_coverage ||= Data.load("frame_coverage", dir: @dir)["coverage"] || {}
    end
  end
end
