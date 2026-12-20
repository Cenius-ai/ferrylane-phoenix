# Ferrylane demo data.
#
# Run directly with `mix run priv/repo/seeds.exs`, as part of `mix ecto.setup`,
# or from the boot path in `Ferrylane.Boot`. The logic lives in
# `Ferrylane.Seeds` so it is compiled and checked with the rest of the app, and
# every insert checks for an existing row first, so running it again creates no
# duplicates.
Ferrylane.Seeds.run()
