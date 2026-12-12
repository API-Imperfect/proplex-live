defmodule Proplex.Workers.NotificationPruner do

  use Oban.Worker, queue: :maintenance

  require Logger

  alias Proplex.Notifications

  @retention_days 30

  @impl Oban.Worker
  def perform(_job) do
    cutoff = DateTime.utc_now() |> DateTime.add(-@retention_days, :day)

    count = Notifications.prune_read(cutoff)

    Logger.info("Pruned read notifications",
    event: :notifications_pruned,
    count: count,
    retention_days: @retention_days
    )

    :ok

  end


end
