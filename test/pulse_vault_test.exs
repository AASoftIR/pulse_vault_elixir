defmodule PulseVaultTest do
  use ExUnit.Case

  alias PulseVault.{Ledger, Vault}

  test "creates snapshots, detects changes, and restores" do
    root = Path.join(System.tmp_dir!(), "pulse_vault_test_#{System.unique_integer([:positive])}")
    source = Path.join(root, "source")
    vault = Path.join(root, "vault")
    restore = Path.join(root, "restore")

    File.mkdir_p!(source)
    File.write!(Path.join(source, "a.txt"), "alpha")
    File.write!(Path.join(source, "b.txt"), "alpha")

    {:ok, first} = Vault.scan(source, vault, report: true)
    assert first.snapshot.totals.files == 2
    assert length(Vault.duplicate_groups(first.snapshot)) == 1

    File.write!(Path.join(source, "a.txt"), "alpha changed")
    File.write!(Path.join(source, "c.md"), "new file")
    File.rm!(Path.join(source, "b.txt"))

    {:ok, second} = Vault.scan(source, vault, report: false)
    assert length(second.diff.added) == 1
    assert length(second.diff.modified) == 1
    assert length(second.diff.deleted) == 1

    {:ok, restored} = Vault.restore(vault, restore, second.snapshot.id)
    assert length(restored.files) == 2
    assert File.read!(Path.join(restore, "a.txt")) == "alpha changed"
    assert File.read!(Path.join(restore, "c.md")) == "new file"

    assert {:ok, %{events: events}} = Ledger.verify(vault)
    assert events >= 3
  end
end
