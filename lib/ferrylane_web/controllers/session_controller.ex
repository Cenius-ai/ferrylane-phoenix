defmodule FerrylaneWeb.SessionController do
  @moduledoc "Sign-in and sign-out over plain HTML forms (works with JS off)."

  use FerrylaneWeb, :controller

  alias Ferrylane.Accounts
  alias FerrylaneWeb.UserAuth

  def new(conn, params) do
    render(conn, :new,
      page_title: "Sign in",
      login: "",
      return_to: UserAuth.return_to(params["return_to"]),
      errors: %{}
    )
  end

  def create(conn, %{"user" => %{"email" => login, "password" => password}} = params) do
    case Accounts.authenticate(login, password) do
      {:ok, user} ->
        conn
        |> UserAuth.log_in_user(user)
        |> put_flash(:info, "Signed in as #{UserAuth.display_name(user)}.")
        |> redirect(to: UserAuth.return_to(params["return_to"]) || UserAuth.home_for(user))

      {:error, :invalid_credentials} ->
        # One message for both wrong-email and wrong-password: never enumerate.
        conn
        |> put_status(:unauthorized)
        |> render(:new,
          page_title: "Sign in",
          login: login,
          return_to: UserAuth.return_to(params["return_to"]),
          errors: %{credentials: "That email and password do not match an account."}
        )
    end
  end

  def create(conn, params) do
    conn
    |> put_status(:bad_request)
    |> render(:new,
      page_title: "Sign in",
      login: "",
      return_to: UserAuth.return_to(params["return_to"]),
      errors: %{credentials: "Enter your email and password to continue."}
    )
  end

  def delete(conn, _params) do
    conn
    |> UserAuth.log_out_user()
    |> put_flash(:info, "You are signed out.")
    |> redirect(to: "/")
  end
end
