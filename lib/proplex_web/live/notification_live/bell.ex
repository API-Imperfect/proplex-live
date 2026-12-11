defmodule ProplexWeb.NotificationLive.Bell do
  use ProplexWeb, :live_view

  alias Proplex.Accounts
  alias Proplex.Notifications
  alias Proplex.Notifications.Broadcast

  @recent_limit 10

  @impl true
  def render(assigns) do
    ~H"""
    <div class="dropdown dropdown-end">
      <div tabindex="0" role="button" class="btn btn-ghost btn-sm relative" aria-label="Notifications">
        <.icon name="hero-bell" class="size-5" />
        <span
          :if={@unread_count > 0}
          class="badge badge-primary badge-xs absolute -right-1 -top-1 px-1"
        >
          {display_count(@unread_count)}
        </span>
      </div>
      <div
        tabindex="0"
        class="dropdown-content menu bg-base-100 rounded-box z-10 mt-1 w-80 p-0 shadow border border-base-300"
      >
        <div class="flex items-center justify-between border-b border-base-300 px-3 py-2">
          <h3 class="font-semibold text-sm">Notifications</h3>
          <button
            :if={@unread_count > 0}
            phx-click="mark_all_read"
            class="text-xs link link-hover"
          >
            Mark all read
          </button>
        </div>

        <%= case @recent do %>
          <% [] -> %>
            <div class="px-4 py-8 text-center text-sm text-base-content/60">
              <.icon name="hero-bell-slash" class="size-6 mx-auto text-base-content/40" />
              <p class="mt-2">No notifications yet.</p>
            </div>
          <% notifs -> %>
            <ul class="max-h-96 overflow-y-auto">
              <li
                :for={n <- notifs}
                class={[
                  "border-b border-base-300 last:border-b-0",
                  is_nil(n.read_at) && "bg-base-200/60"
                ]}
              >
                <button
                  type="button"
                  phx-click="read_and_go"
                  phx-value-id={n.id}
                  class="block w-full text-left px-3 py-2 hover:bg-base-200"
                >
                  <div class="flex items-start gap-2">
                    <span class={[
                      "mt-1.5 size-2 shrink-0 rounded-full",
                      if(is_nil(n.read_at), do: "bg-primary", else: "bg-transparent")
                    ]}>
                    </span>
                    <div class="flex-1 min-w-0">
                      <div class="font-medium text-sm truncate">{n.title}</div>
                      <div class="text-xs text-base-content/70 line-clamp-2">{n.body}</div>
                      <div class="text-xs text-base-content/50 mt-1">
                        {relative_time(n.inserted_at)}
                      </div>
                    </div>
                  </div>
                </button>
              </li>
            </ul>
            <div class="border-t border-base-300">
              <.link
                navigate={~p"/notifications"}
                class="block text-center text-sm px-3 py-2 hover:bg-base-200 rounded-b-box"
              >
                View all notifications
              </.link>
            </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def mount(_params, %{"user_id" => user_id}, socket) do
    user = Accounts.get_user!(user_id)

    if connected?(socket) do
      :ok = Broadcast.subscribe(user.id)
    end

    {
      :ok,
      socket
      |> assign(:user, user)
      |> assign(:unread_count, Notifications.unread_count(user))
      |> assign(:recent, Notifications.recent_for_user(user, @recent_limit)),
      layout: false
    }
  end

  def mount(_params, _session, socket) do
    {
      :ok,
      socket
      |> assign(:user, nil)
      |> assign(:unread_count, 0)
      |> assign(:recent, []),
      layout: false
    }
  end

  @impl true
  def handle_info({:notification_created, notification}, socket) do
    recent =
      [notification | socket.assigns.recent]
      |> Enum.take(@recent_limit)

    unread_info = if is_nil(notification.read_at), do: 1, else: 0

    {:noreply,
     socket
     |> assign(:recent, recent)
     |> assign(:unread_count, socket.assigns.unread_count + unread_info)}
  end

  def handle_info({:notifications_updated, _user_id}, socket) do
    user = socket.assigns.user

    {:noreply,
     socket
     |> assign(:unread_count, Notifications.unread_count(user))
     |> assign(:recent, Notifications.recent_for_user(user, @recent_limit))}
  end

  @impl true
  def handle_event("read_and_go", %{"id" => id}, socket) do
    id = String.to_integer(id)

    case Notifications.mark_read(socket.assigns.user, id) do
      {:ok, %{url: nil}} ->
        {:noreply, socket}

      {:ok, %{url: url}} ->
        {:noreply, push_navigate(socket, to: url)}

      {:error, :not_found} ->
        {:noreply, socket}
    end
  end

  def handle_event("mark_all_read", _params, socket) do
    {:ok, _count} = Notifications.mark_all_read(socket.assigns.user)
    {:noreply, socket}
  end

  defp display_count(n) when n > 99, do: "99+"
  defp display_count(n), do: Integer.to_string(n)

  defp relative_time(%DateTime{} = dt) do
    seconds = DateTime.diff(DateTime.utc_now(), dt, :second)

    cond do
      seconds < 60 -> "Just now"
      seconds < 3_600 -> "#{div(seconds, 60)}m ago"
      seconds < 86_400 -> "#{div(seconds, 3_600)}h ago"
      seconds < 86_400 * 30 -> "#{div(seconds, 86_400)}d ago"
      true -> Calendar.strftime(dt, "%b %-d")
    end
  end
end
