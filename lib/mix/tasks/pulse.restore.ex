defmodule Mix.Tasks.Pulse.Restore do
  use Mix.Task

  @shortdoc "Restore a snapshot to a target folder"

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} =
      OptionParser.parse(args, strict: [vault: :string, snapshot: :string, to: :string])

    vault = opts[:vault] || ".pulse_vault"
    target = opts[:to] || Mix.raise("Missing --to TARGET_FOLDER")
    snapshot = opts[:snapshot] || :latest

    CLI.banner()

    case Vault.restore(vault, target, snapshot) do
      {:ok, result} ->
        IO.puts("✅ Restored snapshot #{result.snapshot}")
        IO.puts("📁 Target: #{result.target}")
        IO.puts("📦 Files restored: #{length(result.files)}")

      {:error, reason} ->
        Mix.raise("Restore failed: #{inspect(reason)}")
    end
  end
end
