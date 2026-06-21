defmodule PulseVault.CLI do
  @moduledoc false

  alias PulseVault.Util

  def banner do
    IO.puts("""

    ╔════════════════════════════════════════════════════════════╗
    ║ PulseVault — local-first data loss prevention for humans ║
    ╚════════════════════════════════════════════════════════════╝
    """)
  end

  def print_scan_summary(summary) do
    snapshot = summary.snapshot
    diff = summary.diff

    IO.puts("\n✅ Snapshot created: #{snapshot.id}")
    IO.puts("📁 Source: #{snapshot.source}")
    IO.puts("🧠 Files: #{snapshot.totals.files} | unique blobs: #{snapshot.totals.unique_blobs} | size: #{Util.human_bytes(snapshot.totals.bytes)}")
    IO.puts("🕒 Time: #{summary.elapsed_ms}ms")
    IO.puts("✨ Added: #{length(diff.added)} | 🛠 Modified: #{length(diff.modified)} | 🕳 Deleted: #{length(diff.deleted)}")

    if snapshot.errors != [] do
      IO.puts("\n⚠️ Scan errors:")
      Enum.each(snapshot.errors, &IO.puts("  - #{&1.path}: #{&1.error}"))
    end

    if summary.report_path do
      IO.puts("\n📊 Report: #{Path.expand(summary.report_path)}")
    end
  end

  def print_find_results(results) do
    if results == [] do
      IO.puts("No matching files in latest snapshot.")
    else
      rows =
        Enum.map(results, fn entry ->
          [entry.path, entry.kind, entry.ext || "", Util.human_bytes(entry.size), Util.short_hash(entry.sha)]
        end)

      print_table(["Path", "Kind", "Ext", "Size", "SHA"], rows)
    end
  end

  def print_snapshots(vault_dir, snapshots) do
    if snapshots == [] do
      IO.puts("No snapshots found in #{vault_dir}")
    else
      IO.puts("Snapshots in #{vault_dir}:\n")
      Enum.each(snapshots, &IO.puts("  - #{&1}"))
    end
  end

  def print_doctor(result) do
    IO.puts("\n🩺 PulseVault doctor")
    IO.puts("Vault: #{result.vault}")

    case result.ledger do
      {:ok, info} -> IO.puts("✅ Ledger chain OK: #{info.events} events, last #{Util.short_hash(info.last_hash)}")
      {:error, error} -> IO.puts("❌ Ledger problem: #{inspect(error)}")
    end

    if result.latest_snapshot do
      IO.puts("✅ Latest snapshot exists")
    else
      IO.puts("❌ No latest snapshot")
    end

    if result.missing_blobs == [] do
      IO.puts("✅ All blobs referenced by latest snapshot exist")
    else
      IO.puts("❌ Missing blobs for:")
      Enum.each(result.missing_blobs, &IO.puts("  - #{&1}"))
    end

    IO.puts(if(result.ok?, do: "\nResult: healthy", else: "\nResult: needs attention"))
  end

  def print_table(headers, rows) do
    widths =
      [headers | rows]
      |> List.zip()
      |> Enum.map(fn col ->
        col
        |> Tuple.to_list()
        |> Enum.map(&(String.length(to_string(&1))))
        |> Enum.max()
      end)

    print_row(headers, widths)
    IO.puts(Enum.map(widths, &String.duplicate("-", &1)) |> Enum.join("  "))
    Enum.each(rows, &print_row(&1, widths))
  end

  defp print_row(cols, widths) do
    line =
      cols
      |> Enum.zip(widths)
      |> Enum.map(fn {col, width} -> String.pad_trailing(to_string(col), width) end)
      |> Enum.join("  ")

    IO.puts(line)
  end
end
