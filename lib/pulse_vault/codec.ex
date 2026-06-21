defmodule PulseVault.Codec do
  @moduledoc """
  Dependency-free persistence.

  Instead of pulling JSON libraries from Hex, PulseVault stores trusted local
  manifests as Erlang External Term Format. That keeps the project offline-safe
  and Windows-friendly while still supporting rich maps/lists/tuples.
  """

  def write_term!(path, term) do
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, :erlang.term_to_binary(term, [:compressed]))
  end

  def read_term!(path) do
    path
    |> File.read!()
    |> :erlang.binary_to_term([:safe])
  end

  def encode_line(term) do
    term
    |> :erlang.term_to_binary([:compressed])
    |> Base.encode64()
  end

  def decode_line(line) do
    line
    |> Base.decode64!()
    |> :erlang.binary_to_term([:safe])
  end
end
