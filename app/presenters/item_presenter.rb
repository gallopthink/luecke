# JSON shape of components/schemas/Item. The exercise never carries the answer key (Content::Exercises.serve).
class ItemPresenter
  def self.call(item)
    {
      id: item.public_id, position: item.position, of: item.learning_session.size, status: item.status_answered? ? "answered" : "served",
      exercise: Content::Exercises.serve(item.exercise, chip_order: item.chip_order)
    }
  end
end
