defmodule Proplex.Accounts.UserNotifier do
  import Swoosh.Email

  alias Proplex.Mailer
  alias Proplex.Accounts.User

  # Delivers the email using the application mailer.
  defp deliver(recipient, subject, body) do
    email =
      new()
      |> to(recipient)
      |> from({"Proplex", "contact@example.com"})
      |> subject(subject)
      |> text_body(body)

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  @doc """
  Deliver instructions to update a user email.
  """
  def deliver_update_email_instructions(user, url) do
    deliver(user.email, "Update email instructions", """

    ==============================

    Hi #{user.email},

    You can change your email by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to log in with a magic link.
  """
  def deliver_login_instructions(user, url) do
    case user do
      %User{confirmed_at: nil} -> deliver_confirmation_instructions(user, url)
      _ -> deliver_magic_link_instructions(user, url)
    end
  end

  defp deliver_magic_link_instructions(user, url) do
    deliver(user.email, "Log in instructions", """

    ==============================

    Hi #{user.email},

    You can log into your account by visiting the URL below:

    #{url}

    If you didn't request this email, please ignore this.

    ==============================
    """)
  end

  defp deliver_confirmation_instructions(user, url) do
    deliver(user.email, "Confirmation instructions", """

    ==============================

    Hi #{user.email},

    You can confirm your account by visiting the URL below:

    #{url}

    If you didn't create an account with us, please ignore this.

    ==============================
    """)
  end

  def deliver_reset_password_instructions(user, url) do
    deliver(user.email, "Reset password instructions", """

    ==============================

    Hi #{user.email},

    You can reset your password by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Written notice that app access has been suspended. Sent when
  Reports.suspend_user/1 transitions a user FROM active TO suspended.
  """
  def deliver_account_suspended(%User{} = user) do
    deliver(user.email, "Your Proplex account has been suspended", """
    Hi #{handle(user)},

    Your Proplex app access has been suspended following admin review.
    This action took effect immediately — active sessions have been
    logged out across all devices.

    Important: this does NOT affect your lease.

      • Your lease and rent obligations remain in force.
      • This is an app-access change only, not a legal eviction.
      • If eviction is ever warranted, you will be notified in advance.

    What to do next:

      • If you believe this was applied in error, reply to this email.
        A property admin reads every reply and will follow up directly.

      • For matters related to your lease, contact your property
        manager through the usual channels. They're unchanged.

    — The Proplex team
    """)
  end

  @doc """
  Written notice that app access has been restored. Sent when
  Reports.reinstate_user/1 transitions a user FROM suspended TO
  active. Reuses the no-op/actual-transition split so an idempotent
  reinstate click on an already-active account doesn't send anything.
  """
  def deliver_account_reinstated(%User{} = user) do
    deliver(user.email, "Your Proplex account has been reinstated", """
    Hi #{handle(user)},

    Your Proplex app access has been restored. You can log in again at
    your usual URL using your existing email and password.

    A few things to keep in mind:

      • Please take a moment to review the community rules:
        #{rules_url()}

      • Report history from before the suspension is preserved. If
        admins reset it during review, you'll see it reflected on
        your profile.

      • If you have questions about what changed or what led to the
        suspension, reply to this email.

    Welcome back.

    — The Proplex team
    """)
  end

  # Private — pick a friendly salutation. Username when we have it,
  # email as the guaranteed fallback.
  defp handle(%User{username: username}) when is_binary(username), do: username
  defp handle(%User{email: email}), do: email

  defp rules_url do
    ProplexWeb.Endpoint.url() <> "/rules"
  end
end
