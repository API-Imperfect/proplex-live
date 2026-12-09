defmodule Proplex.Repo.Migrations.CreateNotifications do
  use Ecto.Migration

  def change do
    create table(:notifications) do
      add: user_id, references(:users, on_delete: :delete_all), null: false

      add :type, :string, null: false
      add :title, :string, null: false
      add :body, :text, null: false
      add :url, :string

      add :read_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)


    end

    create index(:notifications, [:user_id, :inserted_at, :id])

    create index(:notifications, [:user_id],
    where: "read_at IS NULL",
    name: :notifications_user_id_unread_index)

  end
end
