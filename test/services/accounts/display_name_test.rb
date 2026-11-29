require "test_helper"

class Accounts::DisplayNameTest < ActiveSupport::TestCase
  def check(name, user: nil) = Accounts::DisplayName.check(name, user: user)

  test "accepts ordinary names and normalises whitespace" do
    result = check("  Lena   K. ")
    assert result.valid?
    assert_equal "Lena K.", result.name
  end

  test "length is 2 to 20 characters" do
    assert_includes check("A").codes, "length"
    assert_includes check("").codes, "length"
    assert_includes check("x" * 21).codes, "length"
    assert check("xy").valid?
    assert check("x" * 20).valid?
  end

  test "urls, emails and odd characters are not allowed" do
    %w[bob@example.org http://x.de www.test.de name.de <b>x</b> 🙂🙂].each do |bad|
      assert_includes check(bad).codes, "not_allowed", bad
    end
  end

  test "blocklist hits substrings, with digit swaps, and respects whole-word entries" do
    assert_includes check("Du Arschloch").codes, "not_allowed"
    assert_includes check("w1chser").codes, "not_allowed", "digit swap 1->i"
    assert check("Arschberger").valid?, "=arsch is whole-word only"
    assert_includes check("Arsch").codes, "not_allowed"
  end

  test "names are unique case-insensitively and across umlaut spellings" do
    assert_includes check("MARA").codes, "taken"
    assert_includes check("mara").codes, "taken"
    users(:tom).update!(display_name: "Jörg", display_name_key: Accounts::DisplayName.key_for("Jörg"))
    assert_includes check("Joerg").codes, "taken"
    assert_includes check("JÖRG").codes, "taken"
  end

  test "a user may keep or re-case their own name" do
    assert check("MARA", user: users(:mara)).valid?
  end

  test "set stores name and key" do
    Accounts::DisplayName.set(users(:tom), "Tommy")
    assert_equal "Tommy", users(:tom).reload.display_name
    assert_equal "tommy", users(:tom).display_name_key
  end

  test "set raises validation_failed with German texts and machine codes" do
    error = assert_raises(AppError) { Accounts::DisplayName.set(users(:tom), "Mara") }
    assert_equal "validation_failed", error.code
    assert_equal [ "ist schon vergeben" ], error.details[:fields]["display_name"]
    assert_equal [ "taken" ], error.details[:codes]["display_name"]
  end

  test "a locked name cannot be changed" do
    users(:mara).update!(name_locked: true)
    error = assert_raises(AppError) { Accounts::DisplayName.set(users(:mara), "Neuer Name") }
    assert_equal "name_locked", error.code
    assert_equal 403, error.status
  end
end
