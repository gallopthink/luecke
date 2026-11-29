# Raw bearer tokens of the fixture users. Fixture files store only their SHA-256 digests (like production).
module FixtureTokens
  GUEST_NEW = "lk_fixture_guest_new_aaaaaaaaaaaaaaaaaaaaaaaaaaaa".freeze
  GUEST_PROGRESS = "lk_fixture_guest_progress_bbbbbbbbbbbbbbbbbbbb".freeze
  MARA = "lk_fixture_mara_session_cccccccccccccccccccccccc".freeze
  TOM = "lk_fixture_tom_session_dddddddddddddddddddddddd".freeze
  ADMIN = "lk_fixture_admin_session_eeeeeeeeeeeeeeeeeeeeee".freeze
  EXPIRED = "lk_fixture_expired_guest_ffffffffffffffffffffff".freeze
  REVOKED = "lk_fixture_revoked_session_gggggggggggggggggggg".freeze

  PASSWORD = "correct horse battery".freeze
end

module FixtureTokens
  # `raw_token(:mara)` in tests.
  module Access
    def raw_token(name) = FixtureTokens.const_get(name.to_s.upcase)
  end
end
