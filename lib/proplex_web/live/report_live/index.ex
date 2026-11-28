defmodule ProplexWeb.ReportLive.Index do
  use ProplexWeb, :live_view

  alias Proplex.Reports
  alias Proplex.Reports.Report

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-3xl">
        <div class="mb-6 flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">My Reports</h1>
            <p class="mt-1 text-sm text-base-content/70">
              Reports you've filed, newest first. These are confidential to admins - the reported tenant never sees who filed.
            </p>
          </div>

          <.link navigate={~p"/reports/new"} class="btn btn-primary btn-sm">
            <.icon name="hero-plus" class="size-4" /> File a report
          </.link>
        </div>

        <p :if={@rows != []} class="mb-2 text-xs text-base-content/60">
          Showing {length(@rows)} {pluralize(length(@rows), "report", "reports")}{if @next_cursor,
            do: " (more available)"}
        </p>

        <%= case @rows do %>
          <% [] -> %>
            <div class="rounded-box border border-base-300 bg-base-200 px-6 py-12 text-center">
              <.icon name="hero-flag" class="size-12 text-base-content/40" />
              <p class="mt-4 font-medium">You haven't filed any reports.</p>
              <p class="mt-2 text-sm text-base-content/70">
                When a neighbor's behavior is a problem, file a report and your landlord will review it.
              </p>
              <.link navigate={~p"/reports/new"} class="btn btn-primary mt-4">
                File a report
              </.link>
            </div>
          <% rows -> %>
            <div class="space-y-3">
              <article
                :for={row <- rows}
                class="rounded-box border border-base-300 bg-base-200 px-5 py-4"
              >
                <div class="flex items-start justify-between gap-3">
                  <h2 class="text-base font-semibold">{row.title}</h2>
                  <span class="badge badge-outline whitespace-nowrap">
                    {Report.category_label(row.category)}
                  </span>
                </div>

                <div class="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-base-content/70">
                  <span>
                    <.icon name="hero-user" class="size-3" /> Reported {display_name(row.reported)}
                  </span>
                  <span>
                    <.icon name="hero-calendar" class="size-3" />
                    Filed {Calendar.strftime(row.inserted_at, "%b %-d, %Y")}
                  </span>
                </div>

                <p class="mt-2 whitespace-pre-wrap text-sm text-base-content/80">
                  {row.description}
                </p>
              </article>
            </div>

            <div :if={@next_cursor} class="mt-4 flex justify-center">
              <.button
                id="load-more-reports"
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
    reporter = socket.assigns.current_scope.user

    page = Reports.list_reports_for_reporter(reporter)

    {:ok,
     socket
     |> assign(:rows, page.rows)
     |> assign(:next_cursor, page.next_cursor)}
  end

  @impl true
  # No more pages: ignore (e.g. a fast double-click after the last page).
  def handle_event("load_more", _params, %{assigns: %{next_cursor: nil}} = socket),
    do: {:noreply, socket}

  def handle_event("load_more", _params, socket) do
    reporter = socket.assigns.current_scope.user

    page = Reports.list_reports_for_reporter(reporter, cursor: socket.assigns.next_cursor)

    {:noreply,
     socket
     |> assign(:rows, socket.assigns.rows ++ page.rows)
     |> assign(:next_cursor, page.next_cursor)}
  end

  defp display_name(%{profile: %{first_name: first, last_name: last}})
       when is_binary(first) and is_binary(last) and first != "" and last != "" do
    "#{first} #{last}"
  end

  # Fallback: no profile, or the name is blank. Every user has a username.
  defp display_name(%{username: username}), do: "@#{username}"

  defp pluralize(1, singular, _plural), do: singular
  defp pluralize(_n, _singular, plural), do: plural
end
