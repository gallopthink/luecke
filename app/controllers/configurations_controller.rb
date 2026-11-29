# Hotwire Native path configuration (docs/02-architecture.md ADR-14). Static JSON, no identity needed.
class ConfigurationsController < ApplicationController
  skip_before_action :resolve_identity

  RULES = [
    { patterns: [ ".*" ], properties: { context: "default", pull_to_refresh_enabled: true } },
    { patterns: [ "/runden/.*" ], properties: { context: "default", pull_to_refresh_enabled: false } },
    { patterns: [ "/fehler-melden", "/gruppen/beitreten" ], properties: { context: "modal" } }
  ].freeze

  def show
    expires_in 5.minutes, public: true
    render json: { settings: {}, rules: RULES }
  end
end
