# Copies the prebuilt Phoenix and LiveView client bundles into priv/static/js.
#
# Ferrylane serves every asset from its own origin: no CDN, no remote font and
# no outbound request at runtime. The bundles live in the dependencencies, so
# they are vendored into the app's static directory after `mix deps.get`.
script_dir = Path.expand(__DIR__)
root = Path.dirname(script_dir)
File.cd!(root)

deps_path = Mix.Project.deps_path()
target_dir = Path.join(root, "priv/static/js")
File.mkdir_p!(target_dir)

bundles = [
  {:phoenix, "phoenix.min.js"},
  {:phoenix_live_view, "phoenix_live_view.min.js"}
]

Enum.each(bundles, fn {app, file} ->
  source = Path.join([deps_path, to_string(app), "priv", "static", file])
  target = Path.join(target_dir, file)

  if File.exists?(source) do
    File.cp!(source, target)
    IO.puts("[ferrylane] vendored #{file} from deps/#{app}")
  else
    Mix.raise("""
    Missing #{source}.

    Run `mix deps.get` first so the Phoenix and LiveView client bundles can be
    vendored into priv/static/js.
    """)
  end
end)
