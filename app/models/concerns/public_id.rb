# Opaque, prefixed id that leaves the server (docs/api-contract.md section 0: `usr_` + 16 random base32 chars).
# Usage: `include PublicId; public_id_prefix "usr"`.
module PublicId
  extend ActiveSupport::Concern

  ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ".chars.freeze
  RANDOM_LENGTH = 16

  class_methods do
    def public_id_prefix(prefix = nil)
      @public_id_prefix = prefix if prefix
      @public_id_prefix
    end

    def generate_public_id
      "#{public_id_prefix}_#{Array.new(RANDOM_LENGTH) { ALPHABET[SecureRandom.random_number(ALPHABET.size)] }.join}"
    end

    # Scoped lookups use this; a malformed id is simply "not found".
    def find_by_public_id!(value)
      find_by!(public_id: value.to_s)
    end
  end

  included do
    before_validation :assign_public_id, on: :create
    validates :public_id, presence: true, uniqueness: true
  end

  def to_param = public_id

  private

  def assign_public_id
    self.public_id ||= self.class.generate_public_id
  end
end
