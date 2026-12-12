defmodule ProplexWeb.NotificationLive.Index do
  use ProplexWeb, :live_view

  alias Proplex.Notifications
  alias Proplex.Notifications.Broadcast

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-3xl">
        <div class="mb-6 flex items-start justify-between gap-3">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">Notifications</h1>
            <p class="mt-1 text-sm text-base-content/70">
              Everything that's happened on your account, newest first.
            </p>
          </div>

          <.button
            :if={@unread_count > 0}
            id="mark-all-read"
            phx-click="mark_all_read"
            class="btn btn-outline btn-sm"
          >
            <.icon name="hero-check-circle" class="size-4" /> Mark all read
          </.button>
        </div>

        <p :if={@rows != []} class="mb-2 text-xs text-base-content/60">
          Showing {length(@rows)} {pluralize(length(@rows), "notification", "notifications")}{if @next_cursor,
            do: " (more available)"}
        </p>

        <%= case @rows do %>
          <% [] -> %>
            <div class="rounded-box border border-base-300 bg-base-200 px-6 py-12 text-center">
              <.icon name="hero-bell-slash" class="size-12 text-base-content/40" />
              <p class="mt-4 font-medium">No notifications yet.</p>
              <p class="mt-2 text-sm text-base-content/70">
                You'll see events about your issues, reports, and account here as they happen.
              </p>
            </div>
          <% rows -> %>
            <ul class="space-y-3">
              <li :for={n <- rows} id={"notification-#{n.id}"}>
                <button
                  type="button"
                  phx-click="read_and_go"
                  phx-value-id={n.id}
                  class={[
                    "block w-full text-left rounded-box border border-base-300 px-5 py-4 transition-colors hover:border-base-content/40",
                    if(is_nil(n.read_at), do: "bg-base-200", else: "bg-base-100")
                  ]}
                >
                  <div class="flex items-start gap-3">
                    <div class={[
                      "mt-0.5 inline-flex size-8 shrink-0 items-center justify-center rounded-full",
                      icon_bg_class(n.type)
                    ]}>
                      <.icon name={type_icon(n.type)} class="size-4" />
                    </div>
                    <div class="flex-1 min-w-0">
                      <div class="flex items-start justify-between gap-2">
                        <div class="flex items-center gap-2 min-w-0">
                          <h2 class="font-semibold truncate">{n.title}</h2>
                          <span
                            :if={is_nil(n.read_at)}
                            class="badge badge-primary badge-xs shrink-0"
                          >
                            new
                          </span>
                        </div>
                        <span class="text-xs text-base-content/60 whitespace-nowrap">
                          {relative_time(n.inserted_at)}
                        </span>
                      </div>
                      <p class="mt-1 text-sm text-base-content/80 whitespace-pre-wrap">
                        {n.body}
                      </p>
                    </div>
                  </div>
                </button>
              </li>
            </ul>

            <div :if={@next_cursor} class="mt-4 flex justify-center">
              <.button
                id="load-more-notifications"
                phx-click="load_more"
                phx-disable-with="Loading..."
                class="btn btn-outline btn-sm"
              >
                <.icon name="hero-arrow-down" class="size-4" /> Load more
              </.button>
            </div>
        <% end %>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) do
      :ok = Broadcast.subscribe(user.id)
    end

    page = Notifications.list_for_user(user)

    {:ok,
     socket
     |> assign(:rows, page.rows)
     |> assign(:next_cursor, page.next_cursor)
     |> assign(:unread_count, Notifications.unread_count(user))}
  end

  @impl true
  # Guard: a double-click can arrive after the last page, when the cursor is nil.
  # Without this, cursor: nil would reload page one and append duplicates.
  def handle_event("load_more", _params, %{assigns: %{next_cursor: nil}} = socket) do
    {:noreply, socket}
  end

  def handle_event("load_more", _params, socket) do
    user = socket.assigns.current_scope.user
    page = Notifications.list_for_user(user, cursor: socket.assigns.next_cursor)

    {:noreply,
     socket
     |> assign(:rows, socket.assigns.rows ++ page.rows)
     |> assign(:next_cursor, page.next_cursor)}
  end

  def handle_event("read_and_go", %{"id" => id}, socket) do
    id = String.to_integer(id)
    user = socket.assigns.current_scope.user

    case Notifications.mark_read(user, id) do
      {:ok, %{url: nil}} ->
        {:noreply, socket}

      {:ok, %{url: url}} ->
        {:noreply, push_navigate(socket, to: url)}

      {:error, :not_found} ->
        {:noreply, socket}
    end
  end

  def handle_event("mark_all_read", _params, socket) do
    {:ok, _count} = Notifications.mark_all_read(socket.assigns.current_scope.user)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:notification_created, notification}, socket) do
    unread_delta = if is_nil(notification.read_at), do: 1, else: 0

    {:noreply,
     socket
     |> assign(:rows, [notification | socket.assigns.rows])
     |> assign(:unread_count, socket.assigns.unread_count + unread_delta)}
  end

  def handle_info({:notifications_updated, _user_id}, socket) do
    user = socket.assigns.current_scope.user
    page = Notifications.list_for_user(user)

    {:noreply,
     socket
     |> assign(:rows, page.rows)
     |> assign(:next_cursor, page.next_cursor)
     |> assign(:unread_count, Notifications.unread_count(user))}
  end

  defp type_icon(:issue_reported), do: "hero-wrench-screwdriver"
  defp type_icon(:issue_assigned), do: "hero-wrench-screwdriver"
  defp type_icon(:issue_in_progress), do: "hero-wrench-screwdriver"
  defp type_icon(:issue_resolved), do: "hero-check-circle"
  defp type_icon(:report_warning), do: "hero-flag"
  defp type_icon(:admin_review), do: "hero-shield-exclamation"
  defp type_icon(:account_suspended), do: "hero-no-symbol"
  defp type_icon(:account_reinstated), do: "hero-arrow-path"
  defp type_icon(_), do: "hero-bell"

  defp icon_bg_class(:issue_resolved), do: "bg-success/10 text-success"
  defp icon_bg_class(:account_reinstated), do: "bg-success/10 text-success"
  defp icon_bg_class(:report_warning), do: "bg-warning/10 text-warning"
  defp icon_bg_class(:admin_review), do: "bg-warning/10 text-warning"
  defp icon_bg_class(:account_suspended), do: "bg-error/10 text-error"
  defp icon_bg_class(_), do: "bg-primary/10 text-primary"

  defp relative_time(%DateTime{} = dt) do
    seconds = DateTime.diff(DateTime.utc_now(), dt, :second)

    cond do
      seconds < 60 -> "Just now"
      seconds < 3_600 -> "#{div(seconds, 60)}m ago"
      seconds < 86_400 -> "#{div(seconds, 3_600)}h ago"
      seconds < 86_400 * 30 -> "#{div(seconds, 86_400)}d ago"
      true -> Calendar.strftime(dt, "%b %-d, %Y")
    end
  end

  defp pluralize(1, singular, _plural), do: singular
  defp pluralize(_n, _singular, plural), do: plural
end
