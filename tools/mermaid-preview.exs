# Run with the preview's DATABASE_URL and FOREMAN_ROLE=web, never the live database.
unless Foreman.Repo.config()[:database] == "foreman_mermaid_preview" do
  raise "mermaid preview requires foreman_mermaid_preview"
end

root = Path.join(System.tmp_dir!(), "repos/diagrams")
File.mkdir_p!(Path.join(root, "docs"))
File.cp!("test/fixtures/mermaid/diagrams.txt", Path.join(root, "docs/diagrams.md"))

{:ok, config} =
  Foreman.Config.parse_layers([{"defaults", File.read!("priv/foreman.defaults.toml")}])

config =
  Map.put(config, "repos", [
    %{"key" => "foreman", "path" => File.cwd!(), "enabled" => true},
    %{"key" => "diagrams", "path" => root, "enabled" => true}
  ])

Foreman.Repo.insert_all(
  "board_config",
  [
    %{
      id: 1,
      config: config,
      source: "mermaid preview",
      discovered: [],
      loaded_at: DateTime.utc_now()
    }
  ],
  on_conflict: {:replace, [:config]},
  conflict_target: [:id]
)

key = {"diagrams", "draft:mermaid"}
Foreman.Overlay.apply_event(key, {:create, %{title: "Diagram checks"}})
Foreman.Overlay.apply_event(key, :start_spec)

Foreman.Overlay.apply_event(
  key,
  {:approve_spec, %{spec_link: "docs/diagrams.md", design_link: "docs/diagrams.md"}}
)

IO.puts("MERMAID_PREVIEW_SEEDED #{root}")
