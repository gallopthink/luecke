# JSON shape of components/schemas/Topic: grammar topics with their rules (GET /topics).
class TopicPresenter
  def self.list(registry: Grammar::Registry.current)
    tax = registry.taxonomy
    tax.topics.sort_by(&:position).map do |topic|
      rules = tax.rules.select { |r| r.topic == topic.id }.sort_by(&:position).map { |r| { id: r.id, title: r.title_de, cefr: r.cefr } }
      { id: topic.id, title: topic.title_de, board: topic.board, rules: rules }
    end
  end
end
