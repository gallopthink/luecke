module Api
  module V1
    class GroupsController < BaseController
      before_action :require_display_name!, only: %i[create join]

      def index
        render json: { groups: GroupPresenter.list(current_user, base_url: request.base_url) }
      end

      def create
        group = Groups::Create.call(user: current_user, name: params[:name].to_s)
        render json: { group: present(group) }, status: :created
      end

      def join
        group = Groups::Join.call(user: current_user, code: invite_code_param)
        render json: { group: present(group) }
      end

      def preview
        render json: { group: Groups::Preview.call(code: invite_code_param) }
      end

      def show
        render json: { group: present(Groups::Access.find_for_member!(current_user, params[:group_id])) }
      end

      def leave
        Groups::Leave.call(user: current_user, group: params[:group_id])
        head :no_content
      end

      def kick
        Groups::Kick.call(owner: current_user, group: params[:group_id], member_public_id: params[:user_id])
        head :no_content
      end

      def rotate_invite
        group = Groups::RotateInvite.call(owner: current_user, group: params[:group_id])
        render json: { group: present(group) }
      end

      private

      def present(group) = GroupPresenter.call(group, current_user, base_url: request.base_url)

      # `invite_code` (join body, group JSON) and `code` (preview query, /g/:code) both name the same value; either is accepted on both endpoints (D-16).
      def invite_code_param = (params[:invite_code].presence || params[:code]).to_s
    end
  end
end
