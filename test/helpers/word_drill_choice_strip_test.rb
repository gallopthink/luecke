require "test_helper"

# A wrong gender/plural card shows its choices as a bar: the right one green, the learner's pick red (like the sentence grids).
class WordDrillChoiceStripTest < ActionView::TestCase
  include WordDrillHelper

  test "gender: der/die/das with the real article green and the wrong pick red" do
    html = Nokogiri::HTML.fragment(choice_strip({ "format" => "gender", "lemma" => "UI", "article" => "die", "answer" => "das", "result" => false }))
    assert_equal [ "der UI", "die UI", "das UI" ], html.css("li").map { |li| li.children.first.text }
    assert_includes html.css("li")[1]["class"], "casebar__c--ok"
    assert_includes html.css("li")[2]["class"], "casebar__c--bad"
    refute_match(/--/, html.css("li")[0]["class"].sub("casebar__c", ""))
  end

  test "a right answer has no red cell" do
    html = Nokogiri::HTML.fragment(choice_strip({ "format" => "gender", "lemma" => "UI", "article" => "die", "answer" => "die", "result" => true }))
    assert_empty html.css(".casebar__c--bad")
  end

  test "plural: the offered forms, the right one green and the pick red" do
    card = { "format" => "plural", "lemma" => "Ding", "plural" => "Dinge", "options" => %w[Dinge Dinger Dingen Dings], "answer" => "Dingen", "result" => false }
    html = Nokogiri::HTML.fragment(choice_strip(card))
    assert_equal "die Dinge", html.at_css(".casebar__c--ok").children.first.text
    assert_equal "die Dingen", html.at_css(".casebar__c--bad").children.first.text
  end
end

class PronounCardsTest < ActiveSupport::TestCase
  test "a pronoun card asks for the form of a person after a fixed verb: Dativ verb -> dir, Akkusativ verb -> dich" do
    50.times do |i|
      card = Learning::PronounCards.card_for("helfen", rng: Random.new(i))
      dat, akk = Learning::PronounCards::PERSONS.fetch(card["person"])
      assert_equal dat, card["form"]
      assert_equal [ akk, dat ].sort, card["options"].sort
      assert_equal card["sentence"].sub("___", dat), card["full"]
    end
    card = Learning::PronounCards.card_for("einladen", rng: Random.new(1))
    assert_equal Learning::PronounCards::PERSONS.fetch(card["person"]).last, card["form"]
    assert_nil Learning::PronounCards.card_for("sein")
  end

  test "wir and ihr are never asked: uns and euch are the same in both cases" do
    refute Learning::PronounCards::PERSONS.key?("wir")
    Learning::PronounCards::PERSONS.each_value { |dat, akk| refute_equal dat, akk }
  end
end

class CaseClassStripTest < ActionView::TestCase
  include WordDrillHelper

  test "the four choices as on the buttons: 'Dativ + Akkusativ' picked is ONE red cell, 'Dativ' the green one" do
    card = { "format" => "case", "lemma" => "helfen", "klass" => "dat", "options" => %w[akk dat gen datakk], "answer" => "datakk", "result" => false }
    html = Nokogiri::HTML.fragment(case_class_strip(card))
    assert_equal 4, html.css("li").size
    assert_equal [ t("ui.drill.klass.dat") ], html.css(".casebar__c--ok").map { |li| li.children.first.text }
    assert_equal [ t("ui.drill.klass.datakk") ], html.css(".casebar__c--bad").map { |li| li.children.first.text }
  end
end

class PronounCardsTwoObjectsTest < ActiveSupport::TestCase
  test "with two objects the person is the Dativ: Ich gebe ___ das Buch (du) -> dir" do
    card = Learning::PronounCards.card_for("geben", rng: Random.new(1))
    assert_equal "datakk", card["klass"]
    assert_equal "dat", card["form_case"]
    assert_equal Learning::PronounCards::PERSONS.fetch(card["person"]).first, card["form"]
  end

  test "every person-object verb of the verb drill has a pronoun sentence" do
    %w[helfen einladen geben nützen entsprechen informieren überzeugen].each { |v| assert Learning::PronounCards.verb?(v), v }
    Learning::PronounCards::TEMPLATES.each_value { |_, sentence| assert_equal 1, sentence.scan("___").size, sentence }
  end
end
