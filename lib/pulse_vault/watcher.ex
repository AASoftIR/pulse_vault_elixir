defmodule PulseVault.Watcher do
  @moduledoc """
  A self-healing scheduled scanner.

  Instead of relying on native file watchers, this GenServer performs reliable
  interval snapshots. If a scan crashes, the supervisor can restart the watcher.
  """

  use GenServer

  alias PulseVault.{CLI, Vault}

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: via(opts[:name] || :default))
  end

  defp via(name), do: {:via, Registry, {PulseVault.Registry, {:watcher, name}}}

  @impl true
  def init(opts) do
    source = Keyword.fetch!(opts, :source)
    vault = Keyword.fetch!(opts, :vault)
    every_ms = Keyword.get(opts, :every_ms, 60_000)

    state = %{source: source, vault: vault, every_ms: every_ms, scans: 0}
    send(self(), :scan)
    {:ok, state}
  end

  @impl true
  def handle_info(:scan, state) do
    IO.puts("\n🔁 PulseVault watch scan ##{state.scans + 1} at #{DateTime.utc_now() |> DateTime.to_iso8601()}")

    case Vault.scan(state.source, state.vault, report: true) do
      {:ok, summary} -> CLI.print_scan_summary(summary)
      {:error, reason} -> IO.puts("❌ Scan failed: #{inspect(reason)}")
    end

    Process.send_after(self(), :scan, state.every_ms)
    {:noreply, %{state | scans: state.scans + 1}}
  end
end
