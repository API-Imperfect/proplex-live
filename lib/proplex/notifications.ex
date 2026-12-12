defmodule Proplex.Notifications do
  import Ecto.Query

  alias Proplex.Accounts.User
  alias Proplex.Notifications.{Broadcast, Notification}
  alias Proplex.Repo

  def types, do: Notification.types()

  @spec create(User.t(), atom(), String.t(), String.t(), String.t() | nil) ::
          {:ok, Notification.t()} | {:error, Ecto.Changeset.t()}

  def create(%User{} = user, type, title, body, url \\ nil) when is_atom(type) do
    attrs = %{
      user_id: user.id,
      type: type,
      title: title,
      body: body,
      url: url
    }

    %Notification{}
    |> Notification.create_changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, notification} ->
        Broadcast.broadcast_created(notification)
        {:ok, notification}

      error ->
        error
    end
  end

  @spec create_for_many([User.t()], atom(), String.t(), String.t(), String.t() | nil) ::
          {:ok, [Notification.t()]} | {:error, :invalid_type}
  def create_for_many(users, type, title, body, url \\ nil)
      when is_list(users) and is_atom(type) do
    cond do
      users == [] ->
        {:ok, []}

      type not in Notification.types() ->
        {:error, :invalid_type}

      true ->
        now = DateTime.utc_now(:second)

        rows =
          Enum.map(users, fn %User{id: id} ->
            %{
              user_id: id,
              type: type,
              title: title,
              body: body,
              url: url,
              inserted_at: now
            }
          end)

        {_count, inserted} = Repo.insert_all(Notification, rows, returning: true)

        Enum.each(inserted, &Broadcast.broadcast_created/1)

        {:ok, inserted}
    end
  end

  @spec mark_read(User.t(), integer()) :: {:ok, Notification.t()} | {:error, :not_found}
  def mark_read(%User{} = user, notification_id) when is_integer(notification_id) do
    case Repo.get_by(Notification, id: notification_id, user_id: user.id) do
      nil ->
        {:error, :not_found}

      %Notification{} = notification ->
        was_unread? = is_nil(notification.read_at)

        {:ok, updated} =
          notification
          |> Notification.mark_read_changeset()
          |> Repo.update()

        if was_unread?, do: Broadcast.broadcast_updated(user.id)

        {:ok, updated}
    end
  end

  @spec mark_all_read(User.t()) :: {:ok, non_neg_integer()}
  def mark_all_read(%User{id: user_id}) do
    now = DateTime.utc_now(:second)

    {count, _} =
      Repo.update_all(
        from(n in Notification,
          where: n.user_id == ^user_id and is_nil(n.read_at)
        ),
        set: [read_at: now]
      )

    if count > 0, do: Broadcast.broadcast_updated(user_id)

    {:ok, count}
  end

  # Paginated, newest first (paginate's default sort: inserted_at, id).
  def list_for_user(%User{id: user_id}, opts \\ []) do
    query = from n in Notification, where: n.user_id == ^user_id
    Proplex.Pagination.paginate(query, opts)
  end

  # Plain list of the latest `limit` notifications, for the navbar bell.
  def recent_for_user(%User{id: user_id}, limit \\ 10) do
    from(n in Notification,
      where: n.user_id == ^user_id,
      order_by: [desc: n.inserted_at, desc: n.id],
      limit: ^limit
    )
    |> Repo.all()
  end

  def unread_count(%User{id: user_id}) do
    from(n in Notification, where: n.user_id == ^user_id and is_nil(n.read_at))
    |> Repo.aggregate(:count)
  end

  @spec prune_read(DateTime.t()) :: non_neg_integer()
  def prune_read(%DateTime{} = cutoff) do
    {count, _} =
      Repo.delete_all(
        from n in Notification,
          where: not is_nil(n.read_at) and n.read_at < ^cutoff
      )

    count
  end
end
