class AiMessage < ApplicationRecord
  belongs_to :ai_chat

  validates :content, presence: true
  validates :role, inclusion: { in: %w[user assistant] }

  after_create_commit lambda {
    broadcast_append_to ai_chat, target: "messages",
                                 partial: "ai_messages/ai_message",
                                 locals: { ai_message: self }
  }
end
