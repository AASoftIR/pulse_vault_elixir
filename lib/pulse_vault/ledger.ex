defmodule PulseVault.Ledger do
  @moduledoc """
  Append-only tamper-evident event log.

  Every line stores `{hash} {payload}`. The hash includes the previous line's
  hash, forming a local chain. It is not blockchain hype; it is a practical way
  to detect accidental edits/corruption in the vault log.
  """

  alias PulseVault.{Codec, Util}

  @genesis "GENESIS"

  def append!(vault_dir, event) do
    path = ledger_path(vault_dir)
    File.mkdir_p!(Path.dirname(path))

    event = Map.merge(%{at: Util.now_iso()}, event)
    previous = last_hash(path)
    payload = Codec.encode_line(event)
    hash = Util.sha256_binary(previous <> payload)
    File.write!(path, hash <> " " <> payload <> "\n", [:append])
    %{hash: hash, event: event}
  end

  def verify(vault_dir) do
    path = ledger_path(vault_dir)

    if File.exists?(path) do
      path
      |> File.stream!([], :line)
      |> Enum.with_index(1)
      |> Enum.reduce_while({:ok, @genesis, 0}, fn {line, line_no}, {:ok, previous, count} ->
        case String.split(String.trim(line), " ", parts: 2) do
          [stored_hash, payload] ->
            expected = Util.sha256_binary(previous <> payload)

            if expected == stored_hash do
              {:cont, {:ok, stored_hash, count + 1}}
            else
              {:halt, {:error, %{line: line_no, expected: expected, got: stored_hash}}}
            end

          _ ->
            {:halt, {:error, %{line: line_no, error: "malformed ledger line"}}}
        end
      end)
      |> case do
        {:ok, last_hash, count} -> {:ok, %{events: count, last_hash: last_hash}}
        error -> error
      end
    else
      {:ok, %{events: 0, last_hash: @genesis}}
    end
  end

  def events(vault_dir) do
    path = ledger_path(vault_dir)

    if File.exists?(path) do
      path
      |> File.stream!([], :line)
      |> Enum.map(fn line ->
        [_hash, payload] = String.split(String.trim(line), " ", parts: 2)
        Codec.decode_line(payload)
      end)
    else
      []
    end
  end

  defp ledger_path(vault_dir), do: Path.join(vault_dir, "ledger.pvl")

  defp last_hash(path) do
    if File.exists?(path) do
      path
      |> File.stream!([], :line)
      |> Enum.reduce(@genesis, fn line, _acc ->
        line
        |> String.trim()
        |> String.split(" ", parts: 2)
        |> List.first()
      end)
    else
      @genesis
    end
  end
end
