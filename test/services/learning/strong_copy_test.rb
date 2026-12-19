require "test_helper"

# "ein neuem": the ending of the adjective without article, after an article -> that case with and without article (owner, 2026-12-19).
class StrongCopyTest < ActiveSupport::TestCase
  A = Learning::AdjCards

  test "a no-article ending after an article is recognised" do
    assert_equal "pair:strong-weak:dat:m", A.strong_copy_key("mixed", "akk", "m", "em")
    assert_equal "pair:strong-weak:dat:m", A.strong_copy_key("weak", "dat", "m", "em")
    assert_nil A.strong_copy_key("mixed", "dat", "m", "en"), "the article type's own ending: no such belief"
    assert_nil A.strong_copy_key("strong", "dat", "m", "en"), "no article: not this belief"
  end

  test "its practice card is the with/without-article pair of that case" do
    spec = Learning::ContrastCards.parse(A.strong_copy_key("mixed", "akk", "m", "em"))
    assert_equal %w[strong weak], spec[:decls].sort
    assert_equal "dat", spec[:case]
  end
end
