defmodule Mix.Tasks.Pulse.Init do
  use Mix.Task

  @shortdoc "Initialize a local PulseVault"

  @moduledoc """
  Initializes a PulseVault folder.

      mix pulse.init --vault .pulse_vault
      mix pulse.init --sample
  """

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [vault: :string, sample: :boolean])
    CLI.banner()

    vault = opts[:vault] || ".pulse_vault"
    {:ok, vault_path} = Vault.init(vault)
    IO.puts("✅ Vault initialized at #{Path.expand(vault_path)}")

    if opts[:sample] do
      make_sample!()
      IO.puts("✅ Created demo_docs with useful sample files")
    end
  end

  defp make_sample! do
    File.mkdir_p!("demo_docs/projects")
    File.mkdir_p!("demo_docs/personal")

    File.write!("demo_docs/README.md", """
    # Demo Docs

    This folder is intentionally small. Change files here, scan again, and watch PulseVault detect the timeline.
    """)

    File.write!("demo_docs/projects/idea.txt", """
    Build a small local-first tool that protects people from accidental data loss.
    """)

    File.write!("demo_docs/personal/checklist.txt", """
    Passport scan
    University files
    Code projects
    Important contacts
    """)

    File.write!("demo_docs/personal/checklist_copy.txt", """
    Passport scan
    University files
    Code projects
    Important contacts
    """)
  end
end
