defmodule Proplex.Notifications.Notification do

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @types [
    :issue_reported,
    :issue_assigned,
    :issue_in_progress,
    :issue_resolved,
    :report_warning,
    :admin_review,
    :account_suspended,
    :account_reinstated
  ]

  schema "notifications" do
    belongs_to :user, Proplex.Accounts.User

    field :type, Ecto.Enum, values: @types
    field :title, :string
    field :body, :string

    field :url, :string
    field :read_at, :utc_datetime

    timestamps(type: :utc_datetime, updated_at: false)

  end

  def types, do: @types

  def create_changeset(notification, attrs) do
    notification
    |> cast(attrs, [:user_id, :type, :title, :body, :url])
    |> validate_required([:user_id, :type, :title, :body])
    |> validate_length(:title, min: 1, max: 200)
    |> validate_length(:body, min: 1, max: 2_000)
    |> validate_length(:url, max: 500)
    |> assoc_constraint(:user)
  end

  def mark_read_changeset(%__MODULE__{read_at: %DateTime{}} = notification)
  do
    change(notification)
  end

  def mark_read_changeset(%__MODULE__{} = notification)
  do
    change(notification, read_at: DateTime.utc_now(:second))
  end

end
