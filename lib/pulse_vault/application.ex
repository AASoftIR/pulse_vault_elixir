defmodule PulseVault.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: PulseVault.TaskSupervisor},
      {Registry, keys: :unique, name: PulseVault.Registry},
      PulseVault.MemoryIndex
    ]

    opts = [strategy: :one_for_one, name: PulseVault.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
