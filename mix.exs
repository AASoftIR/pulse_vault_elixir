defmodule PulseVault.MixProject do
  use Mix.Project

  def project do
    [
      app: :pulse_vault,
      version: "0.1.0",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: [],
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PulseVault.Application, []}
    ]
  end

  defp aliases do
    [
      setup: ["pulse.init --sample", "pulse.scan --source demo_docs --vault demo_vault --report"]
    ]
  end
end
