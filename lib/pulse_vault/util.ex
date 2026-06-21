defmodule PulseVault.Util do
  @moduledoc """
  Small pure helpers used across PulseVault.
  """

  def now_iso, do: DateTime.utc_now() |> DateTime.to_iso8601()

  def snapshot_id do
    now_iso()
    |> String.replace(~r/[-:.]/, "")
    |> String.replace("T", "_")
    |> String.replace("Z", "Z")
  end

  def sha256_binary(binary), do: :crypto.hash(:sha256, binary) |> Base.encode16(case: :lower)

  def sha256_file!(path) do
    ctx = :crypto.hash_init(:sha256)

    path
    |> File.stream!([], 64 * 1024)
    |> Enum.reduce(ctx, fn chunk, acc -> :crypto.hash_update(acc, chunk) end)
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  def short_hash(hash) when is_binary(hash), do: String.slice(hash, 0, 12)
  def short_hash(other), do: inspect(other)

  def human_bytes(bytes) when is_integer(bytes) and bytes < 1024, do: "#{bytes} B"

  def human_bytes(bytes) when is_integer(bytes) do
    units = ["KB", "MB", "GB", "TB"]

    {value, unit} =
      Enum.reduce_while(units, {bytes / 1024, "KB"}, fn unit, {value, _} ->
        if value < 1024 do
          {:halt, {value, unit}}
        else
          {:cont, {value / 1024, unit}}
        end
      end)

    :io_lib.format("~.2f ~s", [value, unit]) |> IO.iodata_to_binary()
  end

  def normalize_path(path) do
    path
    |> Path.expand()
    |> Path.split()
    |> Enum.join("/")
  end

  def relative_path(path, root) do
    path
    |> Path.relative_to(root)
    |> Path.split()
    |> Enum.join("/")
  end

  def inside?(path, dir) do
    path = normalize_path(path) |> String.downcase()
    dir = normalize_path(dir) |> String.downcase()
    path == dir or String.starts_with?(path, dir <> "/")
  end
end
