defmodule ProplexWeb.UserLive.ProfileShow do
  use ProplexWeb, :live_view

  alias Proplex.Accounts
  alias Proplex.Authorization
  alias Proplex.Reports

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-2xl">
        <div class="relative rounded-box border border-base-300 bg-base-200 px-6 pb-8 pt-12 sm:px-10 sm:pb-10">
          <div class="absolute -top-12 left-1/2 inline-flex size-24 -translate-x-1/2 items-center justify-center rounded-full bg-primary/10 ring-4 ring-base-100">
            <%= if @user.profile.avatar_url do %>
              <img
                src={@user.profile.avatar_url}
                alt="Avatar"
                class="size-24 rounded-full object-cover"
              />
            <% else %>
              <.icon name="hero-user-circle" class="size-16 text-primary" />
            <% end %>
          </div>
          <div class="mt-4 text-center">
            <h1 class="text-2xl font-semibold tracking-tight">
              {display_name(@user)}
            </h1>
            <p class="mt-1 text-sm text-base-content/70">@{@user.username}</p>

            <%!-- Admin-only moderation pills. Flag/suspension state is
                  privileged, so only admins see it. Uses && and ||, not
                  and/or: flagged_at is a DateTime or nil, and `or` only
                  accepts true/false on its left (BadBooleanError). --%>
            <div
              :if={@admin_view? && (@user.flagged_at || @user.suspended_at)}
              class="mt-3 flex flex-wrap justify-center gap-2"
            >
              <span :if={@user.flagged_at} class="badge badge-warning gap-1">
                <.icon name="hero-flag" class="size-3" /> Flagged for review
              </span>
              <span :if={@user.suspended_at} class="badge badge-error gap-1">
                <.icon name="hero-no-symbol" class="size-3" /> App access suspended
              </span>
            </div>
          </div>

          <p :if={@user.profile.bio} class="mt-6 text-center text-base-content/80">
            {@user.profile.bio}
          </p>

          <div class="mt-6 grid grid-cols-3 gap-4 rounded-box border border-base-300 bg-base-100 p-4">
            <div class="text-center">
              <p class="text-2xl font-semibold">{@user.profile.reputation}</p>
              <p class="text-xs text-base-content/60">Reputation</p>
            </div>

            <div class="text-center">
              <p class="text-2xl font-semibold">{format_rating(@user.profile.average_rating)}</p>
              <p class="text-xs text-base-content/60">Avg. rating</p>
            </div>

            <div class="text-center">
              <p class="text-2xl font-semibold">{@user.profile.report_count}</p>
              <p class="text-xs text-base-content/60">Reports</p>
            </div>
          </div>

          <dl class="mt-6 space-y-3 text-sm">
            <div
              :if={@user.profile.gender}
              class="flex justify-between"
            >
              <dt class="text-base-content/60">Gender</dt>
              <dd class="font-medium">{format_gender(@user.profile.gender)}</dd>
            </div>

            <div
              :if={@user.profile.occupation && @user.profile.occupation != :none}
              class="flex justify-between"
            >
              <dt class="text-base-content/60">Occupation</dt>
              <dd class="font-medium">{format_occupation(@user.profile.occupation)}</dd>
            </div>

            <div
              :if={@user.profile.city || @user.profile.country}
              class="flex justify-between"
            >
              <dt class="text-base-content/60">Location</dt>
              <dd class="font-medium">{format_location(@user.profile)}</dd>
            </div>

            <div
              :if={@user.profile.phone_number}
              class="flex justify-between"
            >
              <dt class="text-base-content/60">Phone</dt>
              <dd class="font-medium">{@user.profile.phone_number}</dd>
            </div>

            <div class="flex justify-between">
              <dt class="text-base-content/60">Member since</dt>
              <dd class="font-medium">{Calendar.strftime(@user.inserted_at, "%B %Y")}</dd>
            </div>
          </dl>
          <div :if={own_profile?(@current_scope, @user)} class="mt-6">
            <.link navigate={~p"/users/settings/profile"} class="btn btn-primary w-full">
              <.icon name="hero-pencil-square" class="size-4" /> Edit Profile
            </.link>
          </div>

          <%!-- Shown only when the viewer could actually file this report:
                a same-building neighbour they haven't reported yet. Links to
                the report form with that apartment pre-selected. --%>
          <div :if={@can_report_apt_id} class="mt-6">
            <.link
              id="report-this-tenant"
              navigate={~p"/reports/new?#{[apartment_id: @can_report_apt_id]}"}
              class="btn btn-outline btn-warning w-full"
            >
              <.icon name="hero-flag" class="size-4" /> Report this tenant
            </.link>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp own_profile?(%{user: %{id: id}}, %{id: id}), do: true
  defp own_profile?(_scope, _user), do: false

  @impl true
  def mount(%{"username" => username}, _session, socket) do
    case Accounts.get_user_with_profile_by_username(username) do
      nil ->
        {:ok, socket |> put_flash(:error, "User not found.") |> redirect(to: ~p"/")}

      user ->
        viewer = socket.assigns.current_scope && socket.assigns.current_scope.user

        {:ok,
         socket
         |> assign(:user, user)
         |> assign(:admin_view?, admin_viewer?(viewer))
         |> assign(:can_report_apt_id, can_report_apt_id(viewer, user))}
    end
  end

  # Only admins see the flag/suspension pills.
  defp admin_viewer?(nil), do: false
  defp admin_viewer?(viewer), do: Authorization.has_role?(viewer, "admin")

  # The apartment id to pre-select on /reports/new if the viewer may report
  # this profile's owner, nil otherwise (which hides the button). Uses the
  # same neighbour list as the form, so the button never leads to a form
  # that rejects the tenant.
  defp can_report_apt_id(nil, _user), do: nil

  defp can_report_apt_id(viewer, user) do
    cond do
      viewer.id == user.id ->
        nil

      not Authorization.can?(viewer, :create, :reports) ->
        nil

      true ->
        case Reports.list_reportable_neighbors(viewer) do
          {:ok, _apt, neighbors} ->
            case Enum.find(neighbors, &(&1.user_id == user.id)) do
              nil -> nil
              neighbor -> neighbor.apartment_id
            end

          _ ->
            nil
        end
    end
  end

  defp display_name(user) do
    parts =
      [user.profile.first_name, user.profile.middle_name, user.profile.last_name]
      |> Enum.reject(&(is_nil(&1) or &1 == ""))

    case parts do
      [] -> user.username
      names -> Enum.join(names, " ")
    end
  end

  defp format_occupation(occupation) do
    occupation
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp format_location(profile) do
    [profile.city, profile.country]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp format_rating(rating) when is_float(rating),
    do: :erlang.float_to_binary(rating, decimals: 1)

  defp format_rating(rating), do: to_string(rating)

  defp format_gender(:male), do: "Male"
  defp format_gender(:female), do: "Female"
  defp format_gender(:prefer_not_to_say), do: "Prefer not to say"
end
