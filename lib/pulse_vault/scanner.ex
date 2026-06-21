defmodule PulseVault.Scanner do
  @moduledoc """
  Concurrent file scanner.

  This module is intentionally built around Task.Supervisor: hashing files is
  embarrassingly parallel, and Elixir can supervise those workers cleanly.
  """

  alias PulseVault.Util

  @ignored_dirs ["_build", "deps", ".git", ".elixir_ls", "node_modules"]

  def scan(source_dir, vault_dir, opts \\ []) do
    source_dir = Path.expand(source_dir)
    vault_dir = Path.expand(vault_dir)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())

    files = discover_files(source_dir, vault_dir)

    results =
      Task.Supervisor.async_stream_nolink(
        PulseVault.TaskSupervisor,
        files,
        fn file -> scan_one(source_dir, file) end,
        ordered: false,
        timeout: :infinity,
        max_concurrency: max_concurrency
      )

    Enum.reduce(results, {[], []}, fn
      {:ok, {:ok, entry}}, {entries, errors} -> {[entry | entries], errors}
      {:ok, {:error, error}}, {entries, errors} -> {entries, [error | errors]}
      {:exit, reason}, {entries, errors} -> {entries, [%{path: "unknown", error: inspect(reason)} | errors]}
    end)
    |> then(fn {entries, errors} ->
      {Enum.sort_by(entries, & &1.path), Enum.reverse(errors)}
    end)
  end

  def discover_files(source_dir, vault_dir) do
    source_dir
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.reject(&Util.inside?(&1, vault_dir))
    |> Enum.reject(&ignored_path?(&1, source_dir))
  end

  defp ignored_path?(path, source_dir) do
    rel_parts =
      path
      |> Path.relative_to(source_dir)
      |> Path.split()

    Enum.any?(rel_parts, &(&1 in @ignored_dirs))
  end

  defp scan_one(source_dir, file) do
    try do
      stat = File.stat!(file, time: :posix)
      sha = Util.sha256_file!(file)
      rel = Util.relative_path(file, source_dir)
      ext = file |> Path.extname() |> String.trim_leading(".") |> String.downcase()

      {:ok,
       %{
         path: rel,
         abs_path: Path.expand(file),
         sha: sha,
         size: stat.size,
         mtime: stat.mtime,
         ext: ext,
         kind: classify(ext)
       }}
    rescue
      error -> {:error, %{path: file, error: Exception.message(error)}}
    end
  end

  defp classify(ext) when ext in ~w(ex exs erl hrl js ts py rb php java c h go rs lua), do: "code"
  defp classify(ext) when ext in ~w(md txt org rst doc docx pdf odt), do: "knowledge"
  defp classify(ext) when ext in ~w(jpg jpeg png gif webp svg psd ai), do: "image"
  defp classify(ext) when ext in ~w(mp3 wav flac ogg m4a), do: "audio"
  defp classify(ext) when ext in ~w(mp4 mkv avi mov webm), do: "video"
  defp classify(ext) when ext in ~w(zip rar 7z tar gz), do: "archive"
  defp classify(""), do: "no_ext"
  defp classify(_), do: "other"
end
