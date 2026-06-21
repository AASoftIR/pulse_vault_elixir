defmodule Mix.Tasks.Pulse.Snapshots do
  use Mix.Task

  @shortdoc "List snapshots in a vault"

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [vault: :string])
    vault = opts[:vault] || ".pulse_vault"
    CLI.banner()
    CLI.print_snapshots(vault, Vault.snapshots(vault))
  end
end
