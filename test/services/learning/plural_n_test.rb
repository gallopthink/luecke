require "test_helper"

# "voller Äpfeln": article and adjective right, the Dativ-plural -n put on the noun in another case (owner, 2026-12-18). It is a habit of
# its own ("habit:pl-n"), practised with plural phrases in every case.
class PluralNTest < ActiveSupport::TestCase
  def card(kase, form)
    { "format" => "adj", "gn" => "pl", "case" => kase, "form" => form, "adj_index" => 0 }
  end

  test "the -n slip is told apart from other noun misses" do
    assert Learning::AdjCards.plural_n_slip?(card("gen", "voller Äpfel"), "voller Äpfeln")
    assert Learning::AdjCards.plural_n_slip?(card("dat", "mit vollen Äpfeln"), "mit vollen Äpfel")
    refute Learning::AdjCards.plural_n_slip?(card("gen", "voller Äpfel"), "vollen Äpfeln"), "the ending is wrong too: not only the noun"
    refute Learning::AdjCards.plural_n_slip?(card("gen", "voller Äpfel"), "voller Apfel")
    assert_equal [ "adj", "habit:pl-n" ], Learning::AdjCards.focus(card("gen", "voller Äpfel"), "voller Äpfeln")
  end
end
