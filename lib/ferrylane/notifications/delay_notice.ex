defmodule Ferrylane.Notifications.DelayNotice do
  @moduledoc "A delay notice published to the commuters of one harbour."

  use Ecto.Schema
  import Ecto.Changeset

  alias Ferrylane.Notifications.DelayNotice

  @severities [:info, :minor, :major, :severe]
  @headline_max 140

  schema "delay_notices" do
    field :severity, Ecto.Enum, values: @severities, default: :minor
    field :headline, :string
    field :body, :string
    field :published_at, :utc_datetime
    field :withdrawn_at, :utc_datetime

    belongs_to :harbour, Ferrylane.Ferries.Harbour
    belongs_to :sailing, Ferrylane.Ferries.Sailing
    belongs_to :created_by, Ferrylane.Accounts.User

    has_many :notice_deliveries, Ferrylane.Notifications.NoticeDelivery, foreign_key: :notice_id

    timestamps(type: :utc_datetime)
  end

  def severities, do: @severities
  def headline_max, do: @headline_max

  def changeset(notice, attrs) do
    notice
    |> cast(attrs, [:harbour_id, :sailing_id, :severity, :headline, :body])
    |> update_change(:headline, &normalise/1)
    |> validate_required([:harbour_id, :severity, :headline, :body])
    |> validate_length(:headline,
      min: 4,
      max: @headline_max,
      message: "must be between 4 and #{@headline_max} characters"
    )
    |> validate_length(:body, min: 5, message: "needs at least a short sentence (5 characters)")
    |> assoc_constraint(:harbour)
    |> assoc_constraint(:sailing)
  end

  @doc "Mark a notice as live, clearing any earlier withdrawal."
  def publish_changeset(%DelayNotice{} = notice, %DateTime{} = now) do
    notice
    |> change(published_at: notice.published_at || now, withdrawn_at: nil)
  end

  @doc "Take a notice off the boards without destroying its delivery history."
  def withdraw_changeset(%DelayNotice{} = notice, %DateTime{} = now) do
    change(notice, withdrawn_at: now)
  end

  def published?(%DelayNotice{published_at: nil}), do: false
  def published?(%DelayNotice{withdrawn_at: nil}), do: true
  def published?(%DelayNotice{}), do: false

  def draft?(%DelayNotice{} = notice), do: not published?(notice)

  def severity_label(:info), do: "Info"
  def severity_label(:minor), do: "Minor delay"
  def severity_label(:major), do: "Major delay"
  def severity_label(:severe), do: "Severe disruption"

  @doc "Glyph for a severity so the signal is never carried by colour alone."
  def severity_glyph(:info), do: "i"
  def severity_glyph(:minor), do: "!"
  def severity_glyph(:major), do: "!!"
  def severity_glyph(:severe), do: "!!!"

  defp normalise(nil), do: nil
  defp normalise(headline), do: headline |> to_string() |> String.trim()
end
