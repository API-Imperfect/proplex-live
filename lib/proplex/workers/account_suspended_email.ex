defmodule Proplex.Workers.AccountSuspendedEmail do
  # Background job — written notice to a user that their account's
  # app access has been suspended. Enqueued by Reports.suspend_user/1
  # ONLY when a real active → suspended transition happens (no-op
  # clauses skip the enqueue, so re-suspend doesn't spam).

  # Only the id crosses the Oban boundary. The worker re-fetches the
  # user so the email reflects current state.

  use Oban.Worker, queue: :mailers

  alias Proplex.Accounts
  alias Proplex.Accounts.UserNotifier

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"user_id" => user_id}}) do
    # get_user!/1 raises NoResultsError if the user was deleted between
    # enqueue and perform — Oban treats that as a transient failure and
    # retries until the discard window expires. In practice we don't
    # delete users, so this path is defensive rather than expected.
    user = Accounts.get_user!(user_id)

    case UserNotifier.deliver_account_suspended(user) do
      {:ok, _email} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
