require "test_helper"

class RuleFamiliesTest < Minitest::Test
  def test_every_member_is_a_rule_context_of_the_taxonomy
    codes = Grammar::Registry.current.taxonomy.rcs.map(&:code).to_set
    Learning::RuleFamilies::ALL.each do |f|
      assert_operator f.members.size, :>=, 2, f.id
      f.members.each { |c| assert_includes codes, c, "#{f.id}: #{c}" }
    end
  end

  def test_siblings_are_the_other_members_of_every_family_of_a_code
    assert_equal %w[ADJ.NOM.N.MIXED ADJ.AKK.N.MIXED].sort, (Learning::RuleFamilies.siblings("ADJ.NOM.M.MIXED") & %w[ADJ.NOM.N.MIXED ADJ.AKK.N.MIXED]).sort
    assert_includes Learning::RuleFamilies.siblings("ADJ.AKK.N.MIXED"), "ART.AKK.N.EIN", "member of two families"
    assert_empty Learning::RuleFamilies.siblings("VERB.WERDEN.PRAES")
  end
end
