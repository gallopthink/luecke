# Static pages: legal text (placeholders the operator must replace) and the offline page the service worker serves.
class PagesController < ApplicationController
  def imprint = @screen = Ui::PageScreen.new(kind: :imprint)
  def privacy = @screen = Ui::PageScreen.new(kind: :privacy)
  def offline = @screen = Ui::PageScreen.new(kind: :offline)
end
