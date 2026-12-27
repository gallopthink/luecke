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

class PrepCardsTest < ActiveSupport::TestCase
  P = Learning::PrepCards

  test "Akkusativ preposition: durch ___ Park (der) -> den, out of der / den / dem / des" do
    c = P.card_for("durch", rng: Random.new(1))
    # the noun goes into the gap with the article when the lexicon knows it ("durch den Tunnel")
    assert_equal %w[der den dem des], c["options"].map { |o| o.split.first }
    assert_equal "den", c["form"].split.first
    assert_match(/durch den \w+/i, c["full"])
  end

  test "Genitiv preposition offers des against the everyday dem" do
    c = P.card_for("wegen", rng: Random.new(1))
    assert_equal "des", c["form"].split.first
    assert_equal %w[dem den der des], c["options"].map { |o| o.split.first }.sort
    # the noun is in the gap with its ending, so the -s does not give the Genitiv away (owner, 2026-12-13)
    refute_match(/___ \w+s\b/, c["sentence"])
    assert c["form"].split.last.end_with?("s"), c["form"]
  end

  test "Wechselpräposition: Wo? -> Dativ, Wohin? -> Akkusativ" do
    cards = 30.times.map { |i| P.card_for("auf", rng: Random.new(i)) }
    assert_equal %w[dem den], cards.map { |c| c["form"].split.first }.uniq.sort, "Wo? sentences ask dem, Wohin? sentences den"
    cards.each { |c| assert_equal(c["form"].start_with?("dem") ? "dat" : "akk", c["case"]) if c["case"] }
  end

  test "every preposition of the drill has a sentence, one gap each, two different forms" do
    Learning::CaseWords.all("prep").each do |w|
      next if %w[bis entgegen binnen].include?(w.lemma)
      assert P.prep?(w.lemma), w.lemma
      c = P.card_for(w.lemma, rng: Random.new(2))
      assert_equal 1, c["sentence"].scan("___").size
      assert_equal 4, c["options"].uniq.size, w.lemma
    end
  end
end
