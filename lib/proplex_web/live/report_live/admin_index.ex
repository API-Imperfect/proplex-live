defmodule ProplexWeb.ReportLive.AdminIndex do
  use ProplexWeb, :live_view
  alias Proplex.Reports
  alias Proplex.Reports.Report

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="w-full">
        <div class="mb-6 flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">All Reports</h1>
            <p class="mt-1 text-sm text-base-content/70">
              Misconduct reports across every tenant, newest first. Flag/suspension lives on the tenant's user page.
            </p>
          </div>
          <.link navigate={~p"/admin/reports/new"} class="btn btn-primary btn-sm">
            <.icon name="hero-plus" class="size-4" /> New report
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
              <p class="mt-4 font-medium">No reports filed yet.</p>
              <p class="mt-2 text-sm text-base-content/70">
                When tenants start filing misconduct reports, they'll appear here for triage.
              </p>
            </div>
          <% rows -> %>
            <div class="overflow-x-auto rounded-box border border-base-300 bg-base-200">
              <table class="table table-sm min-w-full">
                <thead>
                  <tr>
                    <th>Filed</th>
                    <th>Reporter</th>
                    <th>Reported</th>
                    <th>Category</th>
                    <th>Title</th>
                  </tr>
                </thead>
                <tbody>
                  <tr :for={report <- rows} class="hover">
                    <td class="whitespace-nowrap text-base-content/70">
                      {Calendar.strftime(report.inserted_at, "%b %-d, %Y")}
                    </td>
                    <td class="whitespace-nowrap">
                      {display_name(report.reporter)}
                    </td>
                    <td class="whitespace-nowrap">
                      <.link
                        navigate={~p"/admin/users/#{report.reported.id}/edit"}
                        class="hover:underline"
                      >
                        {display_name(report.reported)}
                      </.link>
                    </td>

                    <td class="whitespace-nowrap">
                      <span class="badge badge-outline">
                        {Report.category_label(report.category)}
                      </span>
                    </td>
                    <td class="max-w-md truncate">{report.title}</td>
                  </tr>
                </tbody>
              </table>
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
    page = Reports.list_all_reports()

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
    page = Reports.list_all_reports(cursor: socket.assigns.next_cursor)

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
