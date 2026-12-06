defmodule ProplexWeb.ReportLive.AdminNew do
  use ProplexWeb, :live_view

  alias Proplex.Reports
  alias Proplex.Reports.Report

  @title_min 3
  @title_max 120
  @description_min 10
  @description_max 2_000

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-xl">
        <div class="relative rounded-box border border-base-300 bg-base-200 px-6 pb-8 pt-12 sm:px-10 sm:pb-10">
          <div class="absolute -top-7 left-1/2 inline-flex size-14 -translate-x-1/2 items-center justify-center rounded-full bg-warning/10 ring-4 ring-base-100">
            <.icon name="hero-shield-exclamation" class="size-9 text-warning" />
          </div>

          <div class="mb-6 text-center">
            <h1 class="text-2xl font-semibold tracking-tight">New report (admin)</h1>
            <p class="mt-2 text-sm text-base-content/70">
              File a misconduct report against any tenant. You'll be recorded as the reporter, and the report counts toward the user's flag threshold the same as any tenant's filing.
            </p>
          </div>

          <%= case @state do %>
            <% :no_targets -> %>
              <div class="rounded-box bg-base-100 px-6 py-8 text-center">
                <.icon name="hero-user-group" class="size-12 text-base-content/40" />
                <p class="mt-4 font-medium">No tenants available to file against.</p>
                <p class="mt-2 text-sm text-base-content/70">
                  You've already filed reports against every tenant in the system. Reset counts on specific users from their admin page if you need to re-file.
                </p>
                <.link navigate={~p"/admin/reports"} class="btn btn-outline btn-sm mt-4">
                  Back to All Reports
                </.link>
              </div>
            <% :ready -> %>
              <div class="mb-6 rounded-box border border-base-300 bg-base-100 px-4 py-3 text-xs text-base-content/70">
                Admin-initiated reports bypass the tenant weekly rate limit but still follow all other rules (unique pair, escalation thresholds, category enum).
              </div>

              <.form
                for={@form}
                id="admin_report_form"
                phx-change="validate"
                phx-submit="save"
                phx-debounce="400"
              >
                <.input
                  field={@form[:reported_user_id]}
                  type="select"
                  label="Reported tenant"
                  prompt="Pick a tenant"
                  options={@target_options}
                  required
                  phx-mounted={JS.focus()}
                />
                <p class="-mt-1 mb-3 text-xs text-base-content/60">
                  All tenants across all buildings. Tenants you've already reported are hidden.
                </p>

                <.input
                  field={@form[:category]}
                  type="select"
                  label="Category"
                  prompt="Choose one"
                  options={Report.category_options()}
                  required
                />
                <p class="-mt-1 mb-3 text-xs text-base-content/60">
                  Same categories as tenant-filed reports.
                </p>

                <.input
                  field={@form[:title]}
                  type="text"
                  label="Title"
                  placeholder="e.g. Unauthorized subletting"
                  required
                />
                <p class="-mt-1 mb-3 text-xs text-base-content/60">
                  A short summary ({@title_min}–{@title_max} characters).
                </p>
                <.input
                  field={@form[:description]}
                  type="textarea"
                  label="Description"
                  placeholder="What did you observe or find? Dates, evidence, what prior contact (if any) has happened."
                  required
                />
                <p class="-mt-1 mb-3 text-xs text-base-content/60">
                  Factual and specific ({@description_min}–{@description_max} characters).
                </p>

                <div class="mt-4 grid grid-cols-1 gap-2 sm:grid-cols-3">
                  <.link navigate={~p"/admin/reports"} class="btn btn-outline w-full">
                    Cancel
                  </.link>
                  <.button
                    phx-disable-with="Filing..."
                    class="btn btn-primary w-full sm:col-span-2"
                  >
                    File report
                  </.button>
                </div>
              </.form>
          <% end %>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    admin = socket.assigns.current_scope.user

    targets = Reports.list_reportable_tenants_for_admin(admin)

    case targets do
      [] ->
        {:ok,
         socket
         |> assign(:state, :no_targets)}

      rows ->
        {:ok,
         socket
         |> assign(:state, :ready)
         |> assign(:targets, rows)
         |> assign(:target_options, build_options(rows))
         |> assign(:title_min, @title_min)
         |> assign(:title_max, @title_max)
         |> assign(:description_min, @description_min)
         |> assign(:description_max, @description_max)
         |> assign_form(build_changeset(%{}))}
    end
  end

  @impl true
  def handle_event("validate", %{"report" => attrs}, socket) do
    changeset =
      attrs
      |> build_changeset()
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  @impl true
  def handle_event("save", %{"report" => attrs}, socket) do
    admin = socket.assigns.current_scope.user
    form_changeset = build_changeset(attrs)

    if form_changeset.valid? do
      submit(socket, admin, attrs, form_changeset)
    else
      {:noreply, assign_form(socket, Map.put(form_changeset, :action, :validate))}
    end
  end

  defp submit(socket, admin, attrs, form_changeset) do
    user_id = parse_int(Map.get(attrs, "reported_user_id"))

    target = Enum.find(socket.assigns.targets, &(&1.user_id == user_id))

    cond do
      is_nil(user_id) ->
        field_error(socket, form_changeset, :reported_user_id, "pick a tenant")

      is_nil(target) ->
        refresh(
          socket,
          admin,
          "That tenant is no longer available - the list has been refreshed."
        )

      true ->
        create_report(socket, admin, target, attrs, form_changeset)
    end
  end

  defp create_report(socket, admin, target, attrs, form_changeset) do
    report_attrs = %{
      "reported_id" => target.user_id,
      "title" => Map.get(attrs, "title"),
      "description" => Map.get(attrs, "description"),
      "category" => Map.get(attrs, "category")
    }

    case Reports.create_report(admin, report_attrs, skip_rate_limit: true) do
      {:ok, _report, escalation} ->
        {:noreply,
         socket
         |> put_flash(:info, success_flash(escalation))
         |> push_navigate(to: ~p"/admin/reports")}

      {:error, :not_reportable} ->
        refresh(
          socket,
          admin,
          "That tenant's account is no longer available - the list has been refreshed."
        )

      {:error, %Ecto.Changeset{} = report_changeset} ->
        merged =
          form_changeset
          |> copy_error(report_changeset, :title)
          |> copy_error(report_changeset, :description)
          |> copy_error(report_changeset, :category)
          |> copy_error(report_changeset, :reported_id, :reported_user_id)
          |> Map.put(:action, :validate)

        {:noreply, assign_form(socket, merged)}

      # Any other error (:profile_not_found, ...). Must stay last: it would
      # also match {:error, %Ecto.Changeset{}} if it came before that clause.
      {:error, _reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "We couldn't file that report. Please try again.")
         |> assign_form(form_changeset)}
    end
  end

  defp refresh(socket, admin, message) do
    case Reports.list_reportable_tenants_for_admin(admin) do
      [] ->
        {:noreply,
         socket
         |> put_flash(:error, message)
         |> push_navigate(to: ~p"/admin/reports/new")}

      rows ->
        {:noreply,
         socket
         |> put_flash(:error, message)
         |> assign(:targets, rows)
         |> assign(:target_options, build_options(rows))
         |> assign_form(build_changeset(%{}))}
    end
  end

  defp field_error(socket, changeset, field, message) do
    cs =
      changeset
      |> Ecto.Changeset.add_error(field, message)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, cs)}
  end

  defp build_changeset(attrs) do
    types = %{
      reported_user_id: :integer,
      category: Ecto.ParameterizedType.init(Ecto.Enum, values: Report.categories()),
      title: :string,
      description: :string
    }

    {%{}, types}
    |> Ecto.Changeset.cast(attrs, Map.keys(types))
    |> Ecto.Changeset.validate_required([
      :reported_user_id,
      :category,
      :title,
      :description
    ])
    |> Ecto.Changeset.validate_length(:title, min: @title_min, max: @title_max)
    |> Ecto.Changeset.validate_length(:description, min: @description_min, max: @description_max)
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, form: to_form(changeset, as: "report"))
  end

  defp parse_int(value) when is_integer(value), do: value

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {id, ""} -> id
      _ -> nil
    end
  end

  defp parse_int(_), do: nil

  defp build_options(rows) do
    {housed, unhoused} = Enum.split_with(rows, &(&1.building_name != nil))

    grouped =
      housed
      |> Enum.group_by(& &1.building_name)
      |> Enum.sort_by(fn {building, _} -> building end)
      |> Enum.map(fn {building, group_rows} ->
        {building, Enum.map(group_rows, &{housed_label(&1), &1.user_id})}
      end)

    case unhoused do
      [] ->
        grouped

      rows ->
        grouped ++
          [{"No active tenancy", Enum.map(rows, &{display_name(&1), &1.user_id})}]
    end
  end

  defp housed_label(row) do
    "Unit #{row.unit_number} - #{display_name(row)}"
  end

  defp display_name(%{first_name: first, last_name: last})
       when is_binary(first) and is_binary(last) and first != "" and last != "" do
    "#{first} #{last}"
  end

  defp display_name(%{username: username}) when is_binary(username), do: "@#{username}"

  defp copy_error(target, source, source_field, target_field \\ nil) do
    target_field = target_field || source_field

    case source.errors[source_field] do
      nil -> target
      {msg, opts} -> Ecto.Changeset.add_error(target, target_field, msg, opts)
    end
  end

  defp success_flash(:no_escalation), do: "Report filed."

  defp success_flash(:warning_triggered),
    do: "Report filed. The tenant will receive an advisory email."

  defp success_flash(:admin_review_triggered),
    do: "Report filed. This tenant has been flagged for admin review."
end
