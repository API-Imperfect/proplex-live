defmodule Proplex.Workers.AccountReinstatedEmail do
  # Background job — written notice that app access has been restored.
  # Enqueued by Reports.reinstate_user/1 ONLY on a real suspended →
  # active transition (the no-op clause for already-active users
  # skips the enqueue).

  use Oban.Worker, queue: :mailers

  alias Proplex.Accounts
  alias Proplex.Accounts.UserNotifier

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"user_id" => user_id}}) do
    user = Accounts.get_user!(user_id)

    case UserNotifier.deliver_account_reinstated(user) do
      {:ok, _email} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
