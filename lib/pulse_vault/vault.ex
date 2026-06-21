defmodule PulseVault.Vault do
  @moduledoc """
  The core PulseVault engine.

  A vault is a content-addressed backup store:
  - files are hashed with SHA-256;
  - identical content is stored once;
  - snapshots preserve the folder timeline;
  - restore rebuilds files from blob hashes;
  - doctor verifies the ledger and blobs.
  """

  alias PulseVault.{Codec, Ledger, MemoryIndex, Reporter, Scanner, Util}

  @version 1

  def init(vault_dir) do
    vault_dir = Path.expand(vault_dir)
    new_vault? = not File.exists?(Path.join(vault_dir, "ledger.pvl"))

    Enum.each(~w(blobs snapshots reports), &File.mkdir_p!(Path.join(vault_dir, &1)))

    readme = Path.join(vault_dir, "README_PULSE_VAULT.txt")

    unless File.exists?(readme) do
      File.write!(readme, """
      PulseVault local data safety vault
      =================================

      Do not edit files inside this folder manually.
      Use `mix pulse.scan`, `mix pulse.report`, `mix pulse.find`, `mix pulse.restore`, and `mix pulse.doctor`.
      """)
    end

    if new_vault?, do: Ledger.append!(vault_dir, %{type: :vault_initialized})
    {:ok, vault_dir}
  end

  def scan(source_dir, vault_dir, opts \\ []) do
    source_dir = Path.expand(source_dir)
    vault_dir = Path.expand(vault_dir)
    init(vault_dir)

    started_at = System.monotonic_time(:millisecond)
    {entries, errors} = Scanner.scan(source_dir, vault_dir, opts)

    Enum.each(entries, fn entry ->
      ensure_blob!(entry.abs_path, vault_dir, entry.sha)
    end)

    id = Util.snapshot_id()

    snapshot = %{
      version: @version,
      id: id,
      created_at: Util.now_iso(),
      source: source_dir,
      files: Enum.map(entries, &Map.drop(&1, [:abs_path])),
      errors: errors,
      totals: totals(entries, errors)
    }

    snapshot_path = snapshot_path(vault_dir, id)
    Codec.write_term!(snapshot_path, snapshot)
    File.write!(Path.join(vault_dir, "LATEST"), id)
    MemoryIndex.put_snapshot(snapshot)

    previous = previous_snapshot(vault_dir, id)
    diff = diff(previous, snapshot)

    Ledger.append!(vault_dir, %{
      type: :snapshot_created,
      snapshot: id,
      source: source_dir,
      files: snapshot.totals.files,
      bytes: snapshot.totals.bytes,
      added: length(diff.added),
      modified: length(diff.modified),
      deleted: length(diff.deleted),
      errors: length(errors)
    })

    report_path =
      if Keyword.get(opts, :report, false) do
        Reporter.write_report!(vault_dir, snapshot, previous, diff)
      end

    elapsed_ms = System.monotonic_time(:millisecond) - started_at

    {:ok,
     %{
       snapshot: snapshot,
       previous: previous,
       diff: diff,
       report_path: report_path,
       elapsed_ms: elapsed_ms
     }}
  end

  def restore(vault_dir, target_dir, snapshot_id \\ :latest) do
    vault_dir = Path.expand(vault_dir)
    target_dir = Path.expand(target_dir)
    snapshot = read_snapshot!(vault_dir, snapshot_id)
    File.mkdir_p!(target_dir)

    restored =
      Enum.map(snapshot.files, fn entry ->
        source = blob_path(vault_dir, entry.sha)
        dest = Path.join(target_dir, entry.path)
        File.mkdir_p!(Path.dirname(dest))
        File.cp!(source, dest)
        entry.path
      end)

    Ledger.append!(vault_dir, %{
      type: :snapshot_restored,
      snapshot: snapshot.id,
      target: target_dir,
      files: length(restored)
    })

    {:ok, %{snapshot: snapshot.id, target: target_dir, files: restored}}
  end

  def find(vault_dir, query, limit \\ 25) do
    snapshot = read_snapshot!(vault_dir, :latest)
    MemoryIndex.put_snapshot(snapshot)
    MemoryIndex.search(query, limit)
  end

  def doctor(vault_dir) do
    vault_dir = Path.expand(vault_dir)
    latest = read_snapshot(vault_dir, :latest)
    ledger = Ledger.verify(vault_dir)

    missing_blobs =
      case latest do
        {:ok, snapshot} ->
          snapshot.files
          |> Enum.reject(fn entry -> File.exists?(blob_path(vault_dir, entry.sha)) end)
          |> Enum.map(& &1.path)

        _ ->
          []
      end

    %{
      vault: vault_dir,
      ledger: ledger,
      latest_snapshot: match?({:ok, _}, latest),
      missing_blobs: missing_blobs,
      ok?: match?({:ok, _}, ledger) and missing_blobs == []
    }
  end

  def snapshots(vault_dir) do
    vault_dir
    |> Path.join("snapshots/*.snapshot")
    |> Path.wildcard()
    |> Enum.map(&Path.basename(&1, ".snapshot"))
    |> Enum.sort()
  end

  def read_snapshot(vault_dir, :latest) do
    latest_file = Path.join(vault_dir, "LATEST")

    if File.exists?(latest_file) do
      id = latest_file |> File.read!() |> String.trim()
      read_snapshot(vault_dir, id)
    else
      {:error, :no_latest_snapshot}
    end
  end

  def read_snapshot(vault_dir, id) when is_binary(id) do
    path = snapshot_path(vault_dir, id)

    if File.exists?(path) do
      {:ok, Codec.read_term!(path)}
    else
      {:error, {:snapshot_not_found, id}}
    end
  end

  def read_snapshot!(vault_dir, id) do
    case read_snapshot(vault_dir, id) do
      {:ok, snapshot} -> snapshot
      {:error, reason} -> raise "Could not read snapshot: #{inspect(reason)}"
    end
  end

  def diff(nil, current), do: diff(%{files: []}, current)

  def diff(previous, current) do
    old = Map.new(previous.files, &{&1.path, &1})
    new = Map.new(current.files, &{&1.path, &1})

    added = for {path, entry} <- new, not Map.has_key?(old, path), do: entry
    deleted = for {path, entry} <- old, not Map.has_key?(new, path), do: entry

    modified =
      for {path, entry} <- new,
          old_entry = old[path],
          old_entry && old_entry.sha != entry.sha do
        %{path: path, before: old_entry.sha, after: entry.sha, size: entry.size}
      end

    %{added: Enum.sort_by(added, & &1.path), modified: Enum.sort_by(modified, & &1.path), deleted: Enum.sort_by(deleted, & &1.path)}
  end

  def duplicate_groups(snapshot) do
    snapshot.files
    |> Enum.group_by(& &1.sha)
    |> Enum.filter(fn {_sha, entries} -> length(entries) > 1 end)
    |> Enum.map(fn {sha, entries} -> %{sha: sha, size: hd(entries).size, paths: Enum.map(entries, & &1.path)} end)
    |> Enum.sort_by(fn group -> {-length(group.paths), group.sha} end)
  end

  def extension_stats(snapshot) do
    snapshot.files
    |> Enum.group_by(&(&1.ext || ""))
    |> Enum.map(fn {ext, entries} -> {blank_ext(ext), length(entries), Enum.reduce(entries, 0, &(&1.size + &2))} end)
    |> Enum.sort_by(fn {_ext, count, bytes} -> {-count, -bytes} end)
  end

  def risk_flags(snapshot) do
    zero = Enum.filter(snapshot.files, &(&1.size == 0))
    huge = Enum.filter(snapshot.files, &(&1.size > 100 * 1024 * 1024))
    no_ext = Enum.filter(snapshot.files, &((&1.ext || "") == ""))

    %{
      zero_byte_files: Enum.map(zero, & &1.path),
      huge_files: Enum.map(huge, & &1.path),
      files_without_extension: Enum.take(Enum.map(no_ext, & &1.path), 50)
    }
  end

  defp previous_snapshot(vault_dir, current_id) do
    vault_dir
    |> snapshots()
    |> Enum.filter(&(&1 < current_id))
    |> List.last()
    |> case do
      nil -> nil
      id -> read_snapshot!(vault_dir, id)
    end
  end

  defp totals(entries, errors) do
    %{
      files: length(entries),
      bytes: Enum.reduce(entries, 0, &(&1.size + &2)),
      errors: length(errors),
      unique_blobs: entries |> Enum.map(& &1.sha) |> MapSet.new() |> MapSet.size()
    }
  end

  defp ensure_blob!(source_file, vault_dir, sha) do
    dest = blob_path(vault_dir, sha)

    unless File.exists?(dest) do
      File.mkdir_p!(Path.dirname(dest))
      File.cp!(source_file, dest)
    end
  end

  defp blob_path(vault_dir, sha), do: Path.join([vault_dir, "blobs", String.slice(sha, 0, 2), sha])
  defp snapshot_path(vault_dir, id), do: Path.join([vault_dir, "snapshots", id <> ".snapshot"])
  defp blank_ext(""), do: "(none)"
  defp blank_ext(ext), do: ext
end
