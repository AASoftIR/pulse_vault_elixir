defmodule PulseVault.Reporter do
  @moduledoc """
  Self-contained HTML report generator.

  PulseVault is not a web app. It generates a static forensic report you can
  open offline, share, or keep beside your vault.
  """

  alias PulseVault.{Util, Vault}

  def write_report!(vault_dir, snapshot, previous, diff) do
    path = Path.join([vault_dir, "reports", "pulse_report_#{snapshot.id}.html"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, html(snapshot, previous, diff))
    path
  end

  def html(snapshot, previous, diff) do
    duplicates = Vault.duplicate_groups(snapshot)
    ext_stats = Vault.extension_stats(snapshot)
    risks = Vault.risk_flags(snapshot)

    """
    <!doctype html>
    <html lang="en">
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1" />
      <title>PulseVault Report #{escape(snapshot.id)}</title>
      <style>
        :root { color-scheme: dark; --bg:#070912; --card:#101624; --card2:#151d2f; --txt:#e8f0ff; --muted:#9fb0d0; --line:#26314a; --hot:#ff5470; --ok:#33d69f; --warn:#ffd166; --blue:#72ddf7; }
        * { box-sizing: border-box; }
        body { margin:0; font-family: Inter, Segoe UI, Arial, sans-serif; background: radial-gradient(circle at top left, #1b2a4a, var(--bg) 42%); color:var(--txt); }
        .wrap { max-width:1200px; margin:auto; padding:36px 18px 60px; }
        .hero { border:1px solid var(--line); background:linear-gradient(135deg, rgba(114,221,247,.12), rgba(255,84,112,.08)); border-radius:28px; padding:28px; box-shadow: 0 20px 80px rgba(0,0,0,.35); }
        h1 { margin:0 0 8px; font-size: clamp(34px, 6vw, 76px); letter-spacing:-.06em; }
        h2 { margin-top:34px; }
        .muted { color:var(--muted); }
        .grid { display:grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap:14px; margin-top:18px; }
        .card { background:rgba(16,22,36,.88); border:1px solid var(--line); border-radius:20px; padding:18px; }
        .metric { font-size:30px; font-weight:800; letter-spacing:-.04em; }
        .label { color:var(--muted); font-size:13px; margin-top:4px; }
        table { width:100%; border-collapse:collapse; overflow:hidden; border-radius:18px; background:var(--card); }
        th, td { text-align:left; padding:11px 12px; border-bottom:1px solid var(--line); vertical-align:top; }
        th { color:#cfe1ff; background:var(--card2); position:sticky; top:0; }
        code { color:#c8f7ff; }
        .pill { display:inline-block; padding:4px 8px; border-radius:999px; background:#1b263b; margin:2px; color:#d9e7ff; font-size:12px; }
        .good { color:var(--ok); } .bad { color:var(--hot); } .warn { color:var(--warn); } .blue { color:var(--blue); }
        .section { margin-top:18px; }
        .paths { max-height:280px; overflow:auto; }
        .footer { margin-top:40px; color:var(--muted); font-size:13px; }
      </style>
    </head>
    <body>
      <main class="wrap">
        <section class="hero">
          <div class="muted">PulseVault local safety report</div>
          <h1>Your folder has a memory.</h1>
          <div>Snapshot <code>#{escape(snapshot.id)}</code> from <code>#{escape(snapshot.source)}</code></div>
          <div class="muted">Created at #{escape(snapshot.created_at)} · Previous snapshot: #{previous_id(previous)}</div>
          <div class="grid">
            #{metric("Files", snapshot.totals.files)}
            #{metric("Stored", Util.human_bytes(snapshot.totals.bytes))}
            #{metric("Unique blobs", snapshot.totals.unique_blobs)}
            #{metric("Errors", snapshot.totals.errors)}
            #{metric("Added", length(diff.added))}
            #{metric("Modified", length(diff.modified))}
            #{metric("Deleted", length(diff.deleted))}
            #{metric("Duplicates", length(duplicates))}
          </div>
        </section>

        <section class="section">
          <h2>Change timeline</h2>
          <div class="grid">
            #{small_list("Added", diff.added, & &1.path, "good")}
            #{small_list("Modified", diff.modified, & &1.path, "warn")}
            #{small_list("Deleted", diff.deleted, & &1.path, "bad")}
          </div>
        </section>

        <section class="section">
          <h2>Duplicate content groups</h2>
          #{duplicates_table(duplicates)}
        </section>

        <section class="section">
          <h2>Extension profile</h2>
          #{extension_table(ext_stats)}
        </section>

        <section class="section">
          <h2>Risk flags</h2>
          <div class="grid">
            #{risk_card("Zero-byte files", risks.zero_byte_files)}
            #{risk_card("Huge files > 100MB", risks.huge_files)}
            #{risk_card("Files without extension", risks.files_without_extension)}
          </div>
        </section>

        <section class="section">
          <h2>Restore command</h2>
          <div class="card"><code>mix pulse.restore --vault .pulse_vault --snapshot #{escape(snapshot.id)} --to rescue_#{escape(snapshot.id)}</code></div>
          <p class="muted">If your vault is outside the source folder, replace <code>.pulse_vault</code> with the full vault path.</p>
        </section>

        <div class="footer">Generated by PulseVault. Static, offline, dependency-free.</div>
      </main>
    </body>
    </html>
    """
  end

  defp metric(label, value), do: "<div class=\"card\"><div class=\"metric\">#{escape(value)}</div><div class=\"label\">#{escape(label)}</div></div>"

  defp previous_id(nil), do: "none"
  defp previous_id(snapshot), do: "<code>#{escape(snapshot.id)}</code>"

  defp small_list(title, entries, get_path, class) do
    paths = Enum.take(entries, 12)

    body =
      if paths == [] do
        "<div class=\"muted\">No #{String.downcase(title)} files.</div>"
      else
        paths
        |> Enum.map(fn entry -> "<div class=\"pill #{class}\">#{escape(get_path.(entry))}</div>" end)
        |> Enum.join("\n")
      end

    more = if length(entries) > 12, do: "<div class=\"muted\">+#{length(entries) - 12} more</div>", else: ""
    "<div class=\"card\"><h3>#{escape(title)}</h3><div class=\"paths\">#{body}#{more}</div></div>"
  end

  defp duplicates_table([]), do: "<div class=\"card muted\">No duplicate file contents found.</div>"

  defp duplicates_table(groups) do
    rows =
      groups
      |> Enum.take(30)
      |> Enum.map(fn group ->
        paths = Enum.map(group.paths, &"<div>#{escape(&1)}</div>") |> Enum.join("")
        "<tr><td><code>#{escape(Util.short_hash(group.sha))}</code></td><td>#{Util.human_bytes(group.size)}</td><td>#{length(group.paths)}</td><td>#{paths}</td></tr>"
      end)
      |> Enum.join("\n")

    "<table><thead><tr><th>Hash</th><th>Size</th><th>Copies</th><th>Paths</th></tr></thead><tbody>#{rows}</tbody></table>"
  end

  defp extension_table(stats) do
    rows =
      stats
      |> Enum.take(40)
      |> Enum.map(fn {ext, count, bytes} ->
        "<tr><td>#{escape(ext)}</td><td>#{count}</td><td>#{Util.human_bytes(bytes)}</td></tr>"
      end)
      |> Enum.join("\n")

    "<table><thead><tr><th>Extension</th><th>Files</th><th>Bytes</th></tr></thead><tbody>#{rows}</tbody></table>"
  end

  defp risk_card(title, paths) do
    body =
      if paths == [] do
        "<div class=\"good\">No issues detected.</div>"
      else
        paths |> Enum.take(30) |> Enum.map(&"<div class=\"pill warn\">#{escape(&1)}</div>") |> Enum.join("")
      end

    more = if length(paths) > 30, do: "<div class=\"muted\">+#{length(paths) - 30} more</div>", else: ""
    "<div class=\"card\"><h3>#{escape(title)}</h3><div class=\"paths\">#{body}#{more}</div></div>"
  end

  defp escape(value) when is_integer(value), do: Integer.to_string(value)
  defp escape(value) when is_float(value), do: Float.to_string(value)

  defp escape(value) do
    value
    |> to_string()
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
