require "test_helper"

# Static pages and PWA assets that no controller renders: they must exist, be German, and stay in sync.
class StaticPagesTest < ActiveSupport::TestCase
  PUBLIC = Rails.root.join("public")

  test "public error pages are German and link the shared stylesheet" do
    %w[400 404 406-unsupported-browser 422 500].each do |name|
      html = PUBLIC.join("#{name}.html").read
      assert_includes html, '<html lang="de">', name
      assert_includes html, 'href="/errors.css"', name
      assert_match(/<h1>[^<]+<\/h1>/, html, name)
      assert_no_match(/The page you|went wrong|Not found/i, html, name)
    end
  end

  test "errors.css starts with the design tokens verbatim" do
    tokens = Rails.root.join("app/assets/stylesheets/tokens.css").read
    assert PUBLIC.join("errors.css").read.start_with?(tokens), "run: rebuild public/errors.css from tokens.css"
  end

  test "web app manifest carries the installability fields and its icons exist" do
    manifest = JSON.parse(ApplicationController.render(template: "pwa/manifest", formats: :json, layout: false))
    assert_equal "de", manifest["lang"]
    assert_equal "standalone", manifest["display"]
    assert_equal "#1C4EA6", manifest["theme_color"]
    assert manifest["name"].present? && manifest["short_name"].present? && manifest["start_url"].present?
    sizes = manifest["icons"].map { |i| [ i["sizes"], i["purpose"] ] }
    assert_includes sizes.map(&:first), "192x192"
    assert_includes sizes.map(&:first), "512x512"
    assert(sizes.any? { |_, p| p == "maskable" })
    %w[icon-192.png icon-512.png maskable-512.png apple-touch-icon.png favicon-32.png icon.svg].each do |f|
      assert PUBLIC.join("icons", f).file?, f
    end
  end
end
