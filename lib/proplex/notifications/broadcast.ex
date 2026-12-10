defmodule Proplex.Notifications.Broadcast do

  alias Proplex.Notifications.Notification

  @spec topic_for_user(integer()) :: String.t()

  defp topic_for_user(user_id), do: "notifications:user:#{user_id}"

  @spec subscribe(integer()) :: :ok | {:error, term()}
  def subscribe(user_id) when is_integer(user_id) do
    Phoenix.PubSub.subscribe(Proplex.PubSub, topic_for_user(user_id))
  end

   @spec broadcast_created(Notification.t()) :: :ok | {:error, term()}
   def broadcast_created(%Notification{user_id: user_id}= notification) do
     Phoenix.PubSub.broadcast(
      Proplex.PubSub,
      topic_for_user(user_id),
      {:notification_created, notification}
     )
   end

   @spec broadcast_updated(integer()) :: :ok | {:error, term()}

   def broadcast_updated(user_id) when is_integer(user_id) do
     Phoenix.PubSub.broadcast(
      Proplex.PubSub,
      topic_for_user(user_id),
      {:notifications_updated, user_id}
     )
   end
end
