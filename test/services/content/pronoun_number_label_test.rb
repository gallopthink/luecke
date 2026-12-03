require "test_helper"

# "sie" as a chip is she or they: in the Dativ (ihr / ihnen) the gap carries Singular or Plural.
class Content::PronounNumberLabelTest < ActiveSupport::TestCase
  def label(gap) = Content::Exercises.number_label(Exercise.new(gap: gap, source: "corpus"))

  test "sie in the Dativ: Plural for they, Singular for she; nothing where the forms are the same" do
    assert_equal "pl", label("type" => "pron", "pron_type" => "personal", "case" => "dat", "person" => "3pl")
    assert_equal "sg", label("type" => "pron", "pron_type" => "personal", "case" => "dat", "person" => "3sg_f")
    assert_nil label("type" => "pron", "pron_type" => "personal", "case" => "akk", "person" => "3pl")
    assert_nil label("type" => "pron", "pron_type" => "personal", "case" => "dat", "person" => "3sg_m")
    assert_nil label("type" => "pron", "pron_type" => "reflexive", "case" => "dat", "person" => "3pl")
  end
end
