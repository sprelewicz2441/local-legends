# Two people who have played a challenge together. Saved automatically when a challenge is accepted, stored as a
# row in each direction so "my friends" is a simple lookup.
class Friendship < ApplicationRecord
  belongs_to :user
  belongs_to :friend, class_name: "User"
  validates :friend_id, uniqueness: { scope: :user_id }
  validate { errors.add(:friend, "can't be yourself") if user_id == friend_id }

  def self.link!(a, b)
    return if a.nil? || b.nil? || a.id == b.id
    [ [ a, b ], [ b, a ] ].each { |u, f| find_or_create_by!(user: u, friend: f) }
  rescue ActiveRecord::RecordNotUnique
    nil # a simultaneous accept already saved it
  end

  def self.unlink!(a, b)
    where(user_id: a.id, friend_id: b.id).or(where(user_id: b.id, friend_id: a.id)).delete_all
  end
end
