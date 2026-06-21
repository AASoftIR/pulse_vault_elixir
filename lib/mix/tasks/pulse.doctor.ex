defmodule Mix.Tasks.Pulse.Doctor do
  use Mix.Task

  @shortdoc "Verify vault health and tamper-evident ledger"

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [vault: :string])
    vault = opts[:vault] || ".pulse_vault"
    CLI.banner()
    vault |> Vault.doctor() |> CLI.print_doctor()
  end
end
