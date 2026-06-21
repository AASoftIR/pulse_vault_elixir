defmodule Mix.Tasks.Pulse.Find do
  use Mix.Task

  @shortdoc "Search the latest snapshot"

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")
    {opts, rest, _invalid} = OptionParser.parse(args, strict: [vault: :string, limit: :integer])
    vault = opts[:vault] || ".pulse_vault"
    query = Enum.join(rest, " ")
    limit = opts[:limit] || 25

    CLI.banner()
    IO.puts("🔎 Searching latest snapshot for: #{inspect(query)}\n")
    Vault.find(vault, query, limit) |> CLI.print_find_results()
  end
end
