class JoinRequestsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_join_request, only: [ :accept, :reject ]

  def create
    game = Game.find(params[:game_id])
    return head :forbidden if JoinRequest.barred?(game: game, user: current_user)
    return head :forbidden if JoinRequest.pending_for?(game: game, user: current_user)
    return head :forbidden unless game.open?
    return head :forbidden if current_user.current_game

    JoinRequest.create!(game: game, user: current_user)
    redirect_to game_type_games_path(game.game_type.slug)
  end

  def accept
    return head :forbidden unless authorized_to_decide?

    @join_request.with_lock do
      return redirect_to game_path(@join_request.game) if @join_request.status != "pending"

      Participant.create!(game: @join_request.game, user: @join_request.user, creator: false)
      @join_request.update!(status: "accepted")
    end
    redirect_to game_path(@join_request.game)
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    @join_request.update!(status: "rejected")
    redirect_to game_path(@join_request.game)
  end

  def reject
    return head :forbidden unless authorized_to_decide?

    @join_request.with_lock do
      return redirect_to game_path(@join_request.game) if @join_request.status != "pending"

      @join_request.update!(status: "rejected")
    end
    redirect_to game_path(@join_request.game)
  end

  private

  def set_join_request
    @join_request = JoinRequest.find(params[:id])
  end

  def authorized_to_decide?
    game = @join_request.game
    is_participant = Participant.active.exists?(game: game, user: current_user)
    return false unless is_participant

    return true unless @join_request.retry?

    Participant.active.exists?(game: game, user: current_user, creator: true)
  end
end
