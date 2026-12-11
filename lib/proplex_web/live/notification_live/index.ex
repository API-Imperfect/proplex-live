defmodule ProplexWeb.NotificationLive.Index do
  use ProplexWeb, :live_view

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-3xl">
        <h1 class="text-2xl font-semibold tracking-tight">Notifications</h1>
        <p class="mt-2 text-sm text-base-content/70">
          Full notification history arrives shortly. For now, the bell in the navbar shows the latest 10.
        </p>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket), do: {:ok, socket}
end
