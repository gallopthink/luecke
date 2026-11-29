require "test_helper"

# Every screen renders from its sample view model without services or fixtures (docs: app/presenters/README.md).
class PreviewsRenderTest < ActionDispatch::IntegrationTest
  Ui::Previews.catalog.each_key do |name|
    test "preview #{name} renders" do
      get "/dev/previews/#{name}"
      assert_response :success
      assert_select "html[lang=de]"
      assert_select "h1", minimum: 1
      assert_select "[style]", false, "no inline styles under the CSP"
    end
  end

  test "the index lists every preview" do
    get "/dev/previews"
    assert_response :success
    assert_select "ul.preview-index li", Ui::Previews.catalog.size
  end
end
