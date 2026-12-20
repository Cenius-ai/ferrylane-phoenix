defmodule FerrylaneWeb.RegistrationController do
  @moduledoc "Commuter self-registration over a plain HTML form."

  use FerrylaneWeb, :controller

  alias Ferrylane.Accounts
  alias FerrylaneWeb.{FormErrors, UserAuth}

  def new(conn, _params) do
    render(conn, :new,
      page_title: "Create your account",
      params: %{},
      errors: %{},
      min_password_length: Ferrylane.Accounts.User.min_password_length()
    )
  end

  def create(conn, %{"user" => params}) do
    case Accounts.register_user(params) do
      {:ok, user} ->
        conn
        |> UserAuth.log_in_user(user)
        |> put_flash(:info, "Welcome aboard, #{UserAuth.display_name(user)}.")
        |> redirect(to: "/subscriptions")

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:new,
          page_title: "Create your account",
          params: params,
          errors: FormErrors.to_map(changeset),
          min_password_length: Ferrylane.Accounts.User.min_password_length()
        )
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> render(:new,
      page_title: "Create your account",
      params: %{},
      errors: %{password: ["Enter an email, a username and a password to continue"]},
      min_password_length: Ferrylane.Accounts.User.min_password_length()
    )
  end
end
