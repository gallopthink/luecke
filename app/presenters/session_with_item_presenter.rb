# JSON shape of components/schemas/SessionWithItem.
class SessionWithItemPresenter
  def self.call(session, item) = { session: SessionPresenter.call(session), item: item && ItemPresenter.call(item) }
end
