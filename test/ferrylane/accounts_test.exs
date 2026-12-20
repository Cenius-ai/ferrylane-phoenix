defmodule Ferrylane.AccountsTest do
  use Ferrylane.DataCase, async: false

  alias Ferrylane.Accounts

  describe "register_user/2" do
    test "hashes the password and can authenticate the new account" do
      assert {:ok, user} =
               Accounts.register_user(%{
                 email: "Mara.Olsson@Example.COM",
                 username: "mara.olsson",
                 password: "sailing-season",
                 password_confirmation: "sailing-season"
               })

      assert user.email == "mara.olsson@example.com"
      assert user.role == :commuter
      refute user.hashed_password == "sailing-season"
      assert String.starts_with?(user.hashed_password, "$2")

      assert {:ok, authenticated} =
               Accounts.authenticate("mara.olsson@example.com", "sailing-season")

      assert authenticated.id == user.id

      assert {:ok, by_username} = Accounts.authenticate("mara.olsson", "sailing-season")
      assert by_username.id == user.id
    end

    test "rejects a duplicate email, a short password and a mismatched confirmation" do
      _existing = user_fixture(email: "taken@example.com", username: "taken")

      assert {:error, changeset} =
               Accounts.register_user(%{
                 email: "taken@example.com",
                 username: "someone-else",
                 password: "long-enough",
                 password_confirmation: "long-enough"
               })

      assert %{email: [_ | _]} = errors_on(changeset)

      assert {:error, changeset} =
               Accounts.register_user(%{
                 email: "new@example.com",
                 username: "new-account",
                 password: "short",
                 password_confirmation: "short"
               })

      assert %{password: [_ | _]} = errors_on(changeset)

      assert {:error, changeset} =
               Accounts.register_user(%{
                 email: "new@example.com",
                 username: "new-account",
                 password: "long-enough",
                 password_confirmation: "different"
               })

      assert %{password_confirmation: [_ | _]} = errors_on(changeset)
    end

    test "rejects an identifier containing HTML metacharacters" do
      assert {:error, changeset} =
               Accounts.register_user(%{
                 email: "sneaky@example.com",
                 username: "<script>x</script>",
                 password: "long-enough",
                 password_confirmation: "long-enough"
               })

      assert %{username: [_ | _]} = errors_on(changeset)
    end

    test "cannot be elevated by request parameters" do
      params = %{
        email: "climber@example.com",
        username: "climber",
        password: "long-enough",
        password_confirmation: "long-enough",
        role: "admin"
      }

      assert {:ok, user} = Accounts.register_user(params)
      assert user.role == :commuter
    end
  end

  describe "authenticate/2" do
    test "returns one error for a wrong password and for an unknown account" do
      user = user_fixture(password: "correct-horse", password_confirmation: "correct-horse")

      assert {:error, :invalid_credentials} = Accounts.authenticate(user.email, "wrong-horse")

      assert {:error, :invalid_credentials} =
               Accounts.authenticate("nobody@example.com", "correct-horse")

      assert {:error, :invalid_credentials} = Accounts.authenticate("nobody@example.com", nil)
    end

    test "admin?/1 reflects the role" do
      assert Accounts.admin?(admin_fixture())
      refute Accounts.admin?(user_fixture())
      refute Accounts.admin?(nil)
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Enum.reduce(opts, message, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
