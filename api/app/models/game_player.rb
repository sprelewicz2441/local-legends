class GamePlayer < ApplicationRecord
  belongs_to :game_session

  scope :humans, -> { where(bot: false) }
end
