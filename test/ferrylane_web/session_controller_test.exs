defmodule FerrylaneWeb.SessionControllerTest do
  use FerrylaneWeb.ConnCase, async: false

  alias Ferrylane.Accounts

  describe "GET /sign-in" do
    test "renders the form with the demo credentials", %{conn: conn} do
      html = conn |> get(~p"/sign-in") |> html_response(200)

      assert html =~ "Sign in"
      assert html =~ "Demo: cenius@cenius.ai / cenius"
      assert html =~ "user[email]"
      assert html =~ "user[password]"
    end
  end

  describe "POST /sign-in" do
    test "signs an admin in and sends them to the timetable", %{conn: conn} do
      admin =
        admin_fixture(
          email: "admin@example.com",
          password: "ops-password",
          password_confirmation: "ops-password"
        )

      conn =
        post(conn, ~p"/sign-in", %{
          "user" => %{"email" => admin.email, "password" => "ops-password"}
        })

      assert redirected_to(conn) == "/admin/sailings"
      assert get_session(conn, :user_id) == admin.id
    end

    test "sends a commuter to their subscriptions", %{conn: conn} do
      user =
        user_fixture(
          email: "commuter@example.com",
          password: "ferry-password",
          password_confirmation: "ferry-password"
        )

      conn =
        post(conn, ~p"/sign-in", %{
          "user" => %{"email" => user.email, "password" => "ferry-password"}
        })

      assert redirected_to(conn) == "/subscriptions"
    end

    test "accepts the username as well as the email", %{conn: conn} do
      user =
        user_fixture(
          username: "ferry.fan",
          password: "ferry-password",
          password_confirmation: "ferry-password"
        )

      conn =
        post(conn, ~p"/sign-in", %{
          "user" => %{"email" => "ferry.fan", "password" => "ferry-password"}
        })

      assert redirected_to(conn) == "/subscriptions"
      assert get_session(conn, :user_id) == user.id
    end

    test "answers a wrong password with one non-enumerating message", %{conn: conn} do
      _user =
        user_fixture(
          email: "known@example.com",
          password: "ferry-password",
          password_confirmation: "ferry-password"
        )

      wrong_password =
        post(conn, ~p"/sign-in", %{
          "user" => %{"email" => "known@example.com", "password" => "nope"}
        })

      unknown_user =
        post(conn, ~p"/sign-in", %{
          "user" => %{"email" => "nobody@example.com", "password" => "nope"}
        })

      assert html_response(wrong_password, 401) =~ "do not match an account"
      assert html_response(unknown_user, 401) =~ "do not match an account"
      refute get_session(wrong_password, :user_id)
    end
  end

  describe "POST /register" do
    test "creates a commuter, signs them in and lands on subscriptions", %{conn: conn} do
      conn =
        post(conn, ~p"/register", %{
          "user" => %{
            "email" => "new.commuter@example.com",
            "username" => "new.commuter",
            "password" => "crossing-time",
            "password_confirmation" => "crossing-time"
          }
        })

      assert redirected_to(conn) == "/subscriptions"
      assert {:ok, user} = Accounts.authenticate("new.commuter@example.com", "crossing-time")
      assert user.role == :commuter
    end

    test "shows inline errors and creates nothing when the form is invalid", %{conn: conn} do
      conn =
        post(conn, ~p"/register", %{
          "user" => %{
            "email" => "not-an-email",
            "username" => "ok-name",
            "password" => "short",
            "password_confirmation" => "different"
          }
        })

      html = html_response(conn, 422)

      assert html =~ "look like name@example.com"
      assert html =~ "at least 6 characters"
      assert html =~ "not match the password"
      assert html =~ "not-an-email"
      assert Accounts.get_user_by_email("not-an-email") == nil
    end
  end

  describe "sign out" do
    test "clears the session and returns to the boards", %{conn: conn} do
      user = user_fixture()

      conn =
        conn
        |> log_in_user(user)
        |> get(~p"/sign-out")

      assert redirected_to(conn) == "/"
      refute get_session(conn, :user_id)
    end
  end

  describe "role guard" do
    test "an anonymous visitor is sent to sign in", %{conn: conn} do
      conn = get(conn, "/admin/notices")

      assert redirected_to(conn) == "/sign-in?return_to=/admin/notices"
    end

    test "a commuter is bounced to the boards with a flash", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/admin/notices")

      assert redirected_to(conn) == "/"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "harbour operations admins"
    end
  end

  describe "GET /health" do
    test "answers ok", %{conn: conn} do
      assert conn |> get("/health") |> response(200) == "ok\n"
    end
  end
end
