require "test_helper"

# Word popovers follow the word class the spelling shows (owner check 2026-11-30).
class Content::GlossaryTest < ActiveSupport::TestCase
  def en(word) = Content::Glossary.lookup(word, "en")

  test "a capitalised word is a noun before it is a verb spelled the same" do
    assert_equal "mountains", en("Bergen")
    assert_equal "reasons", en("Gründen")
    assert_equal "boy", en("Jungen")
  end

  test "a lower-case word never takes the noun entry" do
    assert_equal "tomorrow", en("morgen")
    assert_equal "young", en("junge")
    assert_equal "to eat", en("essen")
    assert_equal "away / gone", en("weg")
  end

  test "a form with its own entry keeps it, and possessive sein is not the verb" do
    assert_equal "museums", en("Museen")
    assert_equal "his / its", en("seinem")
  end
end
