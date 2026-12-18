require "test_helper"

# Generalisations about a people, nation or religious group are not learning material (owner, 2026-12-18).
class Content::StereotypeTest < ActiveSupport::TestCase
  test "groups in the plural are caught, one person is not" do
    assert Content::Stereotype.match?("Wir hören oft, dass gesagt wird, die Japaner seien gute Arbeiter.")
    assert Content::Stereotype.match?("Deutsche sind sehr pünktlich.")
    assert Content::Stereotype.match?("Alle Franzosen essen gern Käse.")
    assert Content::Stereotype.match?("Italiener lieben Pasta.")
    refute Content::Stereotype.match?("Mein Nachbar ist Italiener.")
    refute Content::Stereotype.match?("Er ist Japaner und wohnt in Köln.")
    refute Content::Stereotype.match?("Ich warte auf den Bus.")
    refute Content::Stereotype.match?("Ich habe eine Tochter, die einen Franzosen geheiratet hat.")
    refute Content::Stereotype.match?("Sie wuchs in der Deutschen Demokratischen Republik auf.")
    assert Content::Stereotype.match?("Viele Italiener bleiben bei ihren Eltern wohnen.")
  end
end
