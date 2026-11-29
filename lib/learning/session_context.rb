module Learning
  # The session being filled: `items` (oldest first, Array<Served>) and the weak-at-start `focus` RCs that share the
  # guaranteed drill picks. `key` seeds the soft score together with the position.
  SessionContext = Data.define(:key, :items, :focus, :drill_total) do
    def drill_items = items.select { |i| i.slot_kind == "drill" }
  end
end
