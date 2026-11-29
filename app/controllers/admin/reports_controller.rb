module Admin
  # Review queue (HTML twin of GET /admin/reports): reported sentences (quarantined first) or, with ?art=name, reported names.
  class ReportsController < ApplicationController
    before_action :require_admin!

    def index
      if params[:art] == "name"
        entries, = Reports::Queue.page(kind: "name", limit: 50)
        @screen = Ui::AdminScreen.new(section: :names, entries: entries.map { |e| ReviewEntryPresenter.name(e) })
      else
        entries, = Reports::Queue.page(kind: "sentence", limit: 50)
        @screen = Ui::AdminScreen.new(section: :reports, entries: entries.map { |e| ReviewEntryPresenter.sentence(e) })
      end
    end
  end
end
