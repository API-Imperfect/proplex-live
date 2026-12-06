defmodule ProplexWeb.UserLive.AdminEdit do
  use ProplexWeb, :live_view

  alias Proplex.Apartments
  alias Proplex.Accounts
  alias Proplex.Authorization
  alias Proplex.Reports

  @role_options ~w(tenant technician admin)

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-xl">
        <.link
          navigate={~p"/admin/users"}
          class="mb-4 inline-flex items-center gap-1 text-sm text-base-content/70 hover:text-base-content hover:underline"
        >
          <.icon name="hero-arrow-left" class="size-4" /> Back to Users
        </.link>

        <div class="rounded-box border border-base-300 bg-base-200 px-6 pb-8 pt-6 sm:px-8">
          <%!-- Header: user identity + current role badge. --%>
          <div class="flex items-start justify-between gap-3 border-b border-base-300 pb-4">
            <div>
              <h1 class="text-2xl font-semibold tracking-tight">@{@user.username}</h1>
              <p class="mt-1 text-sm text-base-content/70">{@user.email}</p>
            </div>
            <span class={["badge", role_badge_class(@current_role)]}>
              {@current_role || "(no role)"}
            </span>
          </div>

          <div
            :if={@self_edit?}
            class="mt-6 rounded-box border border-warning/30 bg-warning/10 px-6 py-4 text-sm"
          >
            <p class="font-medium">You can't change your own role.</p>
            <p class="mt-1 text-base-content/70">
              To avoid locking yourself out, self-edits are disabled. Ask another admin to change your role if needed.
            </p>
          </div>

          <div :if={not @self_edit?} class="mt-6">
            <.form
              for={@form}
              id="admin-user-role-form"
              phx-submit="save"
            >
              <.input
                field={@form[:role]}
                type="select"
                label="Role"
                options={@role_options_for_select}
              />

              <div
                :if={@active_tenancy}
                class="mt-3 rounded-box border border-base-300 bg-base-100 px-4 py-3 text-sm"
              >
                <p class="font-medium">Active tenancy</p>
                <p class="mt-1 text-base-content/70">
                  This user currently rents <strong>
                  {@active_tenancy.apartment.building_name} · Unit {@active_tenancy.apartment.unit_number}
                </strong>. Changing their role does NOT end the tenancy — visit
                  <.link
                    navigate={~p"/admin/apartments/#{@active_tenancy.apartment.id}"}
                    class="link"
                  >
                    the apartment page
                  </.link>
                  to end it if needed.
                </p>
              </div>
              <div class="mt-6 grid grid-cols-1 gap-2 sm:grid-cols-3">
                <.link navigate={~p"/admin/users"} class="btn btn-outline w-full">
                  Cancel
                </.link>
                <.button
                  phx-disable-with="Saving..."
                  class="btn btn-primary w-full sm:col-span-2"
                >
                  Save role
                </.button>
              </div>
            </.form>
          </div>
        </div>

        <div
          :if={not @self_edit?}
          class="mt-4 rounded-box border border-base-300 bg-base-200 px-6 pb-6 pt-5 sm:px-8"
        >
          <div class="border-b border-base-300 pb-3">
            <h2 class="text-lg font-semibold">Moderation</h2>
            <p class="mt-1 text-sm text-base-content/70">
              Report history and enforcement actions. Suspension only revokes app access — the lease and rent obligations remain in force,unless otherwise
            </p>
          </div>

          <dl class="mt-4 grid grid-cols-2 gap-x-4 gap-y-3 sm:grid-cols-4">
            <div>
              <dt class="text-xs text-base-content/60">Reputation</dt>
              <dd class="font-medium">{reputation_label(@user.profile)}</dd>
            </div>
            <div>
              <dt class="text-xs text-base-content/60">Reports received</dt>
              <dd class="font-medium">{report_count_label(@user.profile)}</dd>
            </div>
            <div>
              <dt class="text-xs text-base-content/60">Flag status</dt>
              <dd class="font-medium">
                <%= if @user.flagged_at do %>
                  <span class="text-warning">
                    Flagged {Calendar.strftime(@user.flagged_at, "%b %-d, %Y")}
                  </span>
                <% else %>
                  <span class="text-base-content/60">Not flagged</span>
                <% end %>
              </dd>
            </div>
            <div>
              <dt class="text-xs text-base-content/60">App access</dt>
              <dd class="font-medium">
                <%= if @user.suspended_at do %>
                  <span class="text-error">
                    Suspended {Calendar.strftime(@user.suspended_at, "%b %-d, %Y")}
                  </span>
                <% else %>
                  <span class="text-success">Active</span>
                <% end %>
              </dd>
            </div>
          </dl>
          <div class="mt-5 flex flex-wrap gap-2">
            <%= if @user.suspended_at do %>
              <.button phx-click="reinstate" class="btn btn-outline btn-sm">
                <.icon name="hero-arrow-path" class="size-4" /> Reinstate access
              </.button>
            <% else %>
              <.button
                phx-click="suspend"
                data-confirm="Suspend this user's app access? They'll be logged out across all devices immediately. This does NOT end their lease or rent obligations."
                class="btn btn-outline btn-error btn-sm"
              >
                <.icon name="hero-no-symbol" class="size-4" /> Suspend access
              </.button>
            <% end %>
            <.button :if={@user.flagged_at} phx-click="clear_flag" class="btn btn-outline btn-sm">
              <.icon name="hero-check" class="size-4" /> Clear flag
            </.button>

            <.button
              :if={@user.profile && @user.profile.report_count > 0}
              phx-click="reset_count"
              data-confirm="Reset this user's report count to 0 and restore reputation to 100? The underlying report rows stay intact — only the denormalized counters reset."
              class="btn btn-outline btn-sm"
            >
              <.icon name="hero-arrow-uturn-left" class="size-4" /> Reset report count
            </.button>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    user = Accounts.get_user!(id) |> Proplex.Repo.preload(:profile)

    current_role = current_global_role(user)

    self_edit? = user.id == socket.assigns.current_scope.user.id

    active_tenancy =
      case Apartments.get_active_tenancy_for_user(user) do
        nil -> nil
        tenancy -> Proplex.Repo.preload(tenancy, :apartment)
      end

    changeset = change_role_form(%{"role" => current_role})

    {:ok,
     socket
     |> assign(:user, user)
     |> assign(:current_role, current_role)
     |> assign(:self_edit?, self_edit?)
     |> assign(:active_tenancy, active_tenancy)
     |> assign(:role_options_for_select, @role_options)
     |> assign(:form, to_form(changeset, as: "role_form"))}
  end

  @impl true
  def handle_event("save", %{"role_form" => %{"role" => new_role}}, socket) do
    cond do
      socket.assigns.self_edit? ->
        {:noreply, put_flash(socket, :error, "You can't change your own role.")}

      new_role not in @role_options ->
        {:noreply, put_flash(socket, :error, "Unknown role.")}

      new_role == socket.assigns.current_role ->
        {:noreply, put_flash(socket, :info, "Role unchanged.")}

      true ->
        case Authorization.replace_user_role(socket.assigns.user, new_role) do
          {:ok, _role} ->
            {:noreply,
             socket
             |> put_flash(
               :info,
               "@#{socket.assigns.user.username} is now #{new_role}."
             )
             |> push_navigate(to: ~p"/admin/users")}

          {:error, :role_not_found} ->
            {:noreply, put_flash(socket, :error, "Role not found.")}

          {:error, _} ->
            {:noreply, put_flash(socket, :error, "Couldn't update role. Please try again.")}
        end
    end
  end

  def handle_event("suspend", _params, socket) do
    if socket.assigns.self_edit? do
      {:noreply, put_flash(socket, :error, "You can't suspend your own account.")}
    else
      # suspend_user/1 also returns the deleted session tokens. Disconnect
      # those sessions so any page the user has open drops them immediately.
      suspend = fn user ->
        with {:ok, {suspended, tokens}} <- Reports.suspend_user(user) do
          ProplexWeb.UserAuth.disconnect_sessions(tokens)
          {:ok, suspended}
        end
      end

      moderate(socket, suspend, "App access suspended.")
    end
  end

  def handle_event("reinstate", _params, socket) do
    moderate(socket, &Reports.reinstate_user/1, "App access reinstated.")
  end

  def handle_event("clear_flag", _params, socket) do
    moderate(socket, &Reports.clear_flag/1, "Flag cleared.")
  end

  def handle_event("reset_count", _params, socket) do
    wrapped = fn user ->
      case Reports.reset_report_count(user) do
        {:ok, _profile} -> {:ok, user}
        other -> other
      end
    end

    moderate(socket, wrapped, "Report count reset.")
  end

  defp moderate(socket, fun, success_message) do
    user = socket.assigns.user

    case fun.(user) do
      {:ok, _updated} ->
        fresh = Accounts.get_user!(user.id) |> Proplex.Repo.preload(:profile)

        {:noreply,
         socket
         |> assign(:user, fresh)
         |> put_flash(:info, success_message)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Moderation action failed: #{inspect(reason)}")}
    end
  end

  defp current_global_role(user) do
    user
    |> Authorization.list_user_roles()
    |> Enum.find(&is_nil(&1.property_id))
    |> case do
      nil -> nil
      %{name: name} -> name
    end
  end

  defp change_role_form(params) do
    types = %{role: :string}

    {%{}, types}
    |> Ecto.Changeset.cast(params, Map.keys(types))
  end

  defp role_badge_class("admin"), do: "badge-primary"
  defp role_badge_class("technician"), do: "badge-warning"
  defp role_badge_class("tenant"), do: "badge-ghost"
  defp role_badge_class(_), do: "badge-ghost"

  defp reputation_label(nil), do: "-"
  defp reputation_label(%{reputation: r}) when is_number(r), do: "#{r} / 100"
  defp reputation_label(_), do: "-"
  defp report_count_label(nil), do: "0"
  defp report_count_label(%{report_count: n}) when is_integer(n), do: to_string(n)
  defp report_count_label(_), do: "0"
end
