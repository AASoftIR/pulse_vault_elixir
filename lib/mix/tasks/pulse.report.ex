defmodule Mix.Tasks.Pulse.Report do
  use Mix.Task

  @shortdoc "Generate an HTML report for the latest snapshot"

  alias PulseVault.{CLI, Reporter, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [vault: :string, snapshot: :string])
    vault = opts[:vault] || ".pulse_vault"
    snapshot = Vault.read_snapshot!(vault, opts[:snapshot] || :latest)

    previous =
      vault
      |> Vault.snapshots()
      |> Enum.filter(&(&1 < snapshot.id))
      |> List.last()
      |> case do
        nil -> nil
        id -> Vault.read_snapshot!(vault, id)
      end

    diff = Vault.diff(previous, snapshot)
    path = Reporter.write_report!(vault, snapshot, previous, diff)
    CLI.banner()
    IO.puts("📊 Report generated: #{Path.expand(path)}")
  end
end
