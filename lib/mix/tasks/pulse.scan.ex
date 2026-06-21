defmodule Mix.Tasks.Pulse.Scan do
  use Mix.Task

  @shortdoc "Create a deduplicated snapshot of a folder"

  @moduledoc """
  Scans a folder and stores a content-addressed snapshot.

      mix pulse.scan --source C:\\Users\\USER\\Documents --vault C:\\Users\\USER\\pulse_vault --report
      mix pulse.scan --source demo_docs --vault demo_vault --report
  """

  alias PulseVault.{CLI, Vault}

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, invalid} =
      OptionParser.parse(args,
        strict: [source: :string, vault: :string, report: :boolean, concurrency: :integer]
      )

    if invalid != [], do: Mix.raise("Invalid options: #{inspect(invalid)}")

    source = opts[:source] || "."
    vault = opts[:vault] || Path.join(source, ".pulse_vault")
    report? = Keyword.get(opts, :report, false)
    concurrency = opts[:concurrency] || System.schedulers_online()

    CLI.banner()

    case Vault.scan(source, vault, report: report?, max_concurrency: concurrency) do
      {:ok, summary} -> CLI.print_scan_summary(summary)
      {:error, reason} -> Mix.raise("Scan failed: #{inspect(reason)}")
    end
  end
end
