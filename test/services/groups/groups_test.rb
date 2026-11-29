require "test_helper"

class Groups::GroupsTest < ActiveSupport::TestCase
  AT = Time.utc(2026, 10, 14, 12)

  setup do
    @owner = users(:mara)
    @other = users(:tom)
    @other.update!(display_name: "Tom", display_name_key: "tom") if @other.display_name.blank?
  end

  test "create makes the creator owner and member, requires a display name" do
    g = Groups::Create.call(user: @owner, name: "  Lerngruppe  ", at: AT)
    assert_equal "Lerngruppe", g.name
    assert_equal "owner", GroupMembership.find_by(friend_group: g, user: @owner).role
    assert_equal AT + 30.days, g.invite_expires_at
    anon = users(:guest_new)
    assert_equal "display_name_required", assert_raises(AppError) { Groups::Create.call(user: anon, name: "x") }.code
  end

  test "join by code, idempotent, preview shows only name and count" do
    g = Groups::Create.call(user: @owner, name: "G", at: AT)
    assert_equal({ name: "G", member_count: 1 }, Groups::Preview.call(code: g.invite_code, at: AT))
    Groups::Join.call(user: @other, code: g.invite_code, at: AT)
    Groups::Join.call(user: @other, code: g.invite_code, at: AT)
    assert_equal 2, GroupMembership.where(friend_group: g).count
  end

  test "expired and unknown codes are rejected, rotate invalidates the old code" do
    g = Groups::Create.call(user: @owner, name: "G", at: AT)
    assert_equal "invalid_invite_code", assert_raises(AppError) { Groups::Join.call(user: @other, code: g.invite_code, at: AT + 31.days) }.code
    assert_equal "invalid_invite_code", assert_raises(AppError) { Groups::Preview.call(code: "ZZZZ-ZZZZ", at: AT) }.code
    old = g.invite_code
    Groups::RotateInvite.call(owner: @owner, group: g, at: AT + 31.days)
    assert_not_equal old, g.reload.invite_code
    assert_equal "invalid_invite_code", assert_raises(AppError) { Groups::Join.call(user: @other, code: old, at: AT + 31.days) }.code
    Groups::Join.call(user: @other, code: g.invite_code, at: AT + 31.days)
  end

  test "only the owner can rotate or kick; the owner cannot kick themselves" do
    g = Groups::Create.call(user: @owner, name: "G", at: AT)
    Groups::Join.call(user: @other, code: g.invite_code, at: AT)
    assert_equal "forbidden", assert_raises(AppError) { Groups::RotateInvite.call(owner: @other, group: g) }.code
    assert_equal "forbidden", assert_raises(AppError) { Groups::Kick.call(owner: @other, group: g, member_public_id: @owner.public_id) }.code
    assert_equal "forbidden", assert_raises(AppError) { Groups::Kick.call(owner: @owner, group: g, member_public_id: @owner.public_id) }.code
    Groups::Kick.call(owner: @owner, group: g, member_public_id: @other.public_id)
    assert_not GroupMembership.exists?(friend_group: g, user: @other)
  end

  test "owner leaving passes ownership, last member leaving archives the group" do
    g = Groups::Create.call(user: @owner, name: "G", at: AT)
    Groups::Join.call(user: @other, code: g.invite_code, at: AT + 1.hour)
    Groups::Leave.call(user: @owner, group: g, at: AT + 2.hours)
    assert_equal @other.id, g.reload.owner_id
    assert_equal "owner", GroupMembership.find_by(friend_group: g, user: @other).role
    Groups::Leave.call(user: @other, group: g, at: AT + 3.hours)
    assert g.reload.archived_at
    assert_equal "invalid_invite_code", assert_raises(AppError) { Groups::Preview.call(code: g.invite_code, at: AT) }.code
  end

  test "non-members get not_found" do
    g = Groups::Create.call(user: @owner, name: "G", at: AT)
    assert_equal "not_found", assert_raises(AppError) { Groups::Access.find_for_member!(@other, g) }.code
  end
end
