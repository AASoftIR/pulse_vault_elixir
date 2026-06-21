defmodule PulseVault.MemoryIndex do
  @moduledoc """
  A supervised ETS-backed read index for the latest snapshot.

  ETS gives fast in-memory lookups while the vault on disk remains the source
  of truth. This process owns the table and is restarted by OTP if it crashes.
  """

  use GenServer

  @table :pulse_vault_latest_index

  def start_link(_opts), do: GenServer.start_link(__MODULE__, [], name: __MODULE__)

  def put_snapshot(snapshot), do: GenServer.call(__MODULE__, {:put_snapshot, snapshot})

  def search(query, limit \\ 20), do: GenServer.call(__MODULE__, {:search, query, limit})

  def stats, do: GenServer.call(__MODULE__, :stats)

  @impl true
  def init(_opts) do
    table = :ets.new(@table, [:set, :protected, :named_table, read_concurrency: true])
    {:ok, %{table: table, snapshot_id: nil, count: 0}}
  end

  @impl true
  def handle_call({:put_snapshot, snapshot}, _from, state) do
    :ets.delete_all_objects(@table)

    Enum.each(snapshot.files, fn entry ->
      :ets.insert(@table, {String.downcase(entry.path), entry})
    end)

    {:reply, :ok, %{state | snapshot_id: snapshot.id, count: length(snapshot.files)}}
  end

  @impl true
  def handle_call({:search, query, limit}, _from, state) do
    query = String.downcase(to_string(query || ""))

    results =
      @table
      |> :ets.tab2list()
      |> Stream.map(fn {_key, entry} -> entry end)
      |> Stream.filter(fn entry -> matches?(entry, query) end)
      |> Enum.take(limit)

    {:reply, results, state}
  end

  @impl true
  def handle_call(:stats, _from, state), do: {:reply, Map.take(state, [:snapshot_id, :count]), state}

  defp matches?(_entry, ""), do: true

  defp matches?(entry, query) do
    haystack =
      [entry.path, entry.ext, entry.kind, entry.sha]
      |> Enum.join(" ")
      |> String.downcase()

    String.contains?(haystack, query)
  end
end
