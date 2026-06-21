defmodule Mix.Tasks.Pulse.Watch do
  use Mix.Task

  @shortdoc "Keep taking snapshots on an interval"

  @moduledoc """
  Starts a supervised watcher that scans repeatedly.

      mix pulse.watch --source C:\\Users\\USER\\Documents --vault C:\\Users\\USER\\pulse_vault --every 60
  """

  alias PulseVault.{CLI, Watcher}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} =
      OptionParser.parse(args, strict: [source: :string, vault: :string, every: :integer])

    source = opts[:source] || "."
    vault = opts[:vault] || Path.join(source, ".pulse_vault")
    every = max(opts[:every] || 60, 5)

    CLI.banner()
    IO.puts("👁 Watching #{Path.expand(source)}")
    IO.puts("🧰 Vault: #{Path.expand(vault)}")
    IO.puts("⏱ Interval: #{every}s")
    IO.puts("Press Ctrl+C twice to stop.\n")

    {:ok, _pid} = Watcher.start_link(source: source, vault: vault, every_ms: every * 1_000)
    Process.sleep(:infinity)
  end
end
