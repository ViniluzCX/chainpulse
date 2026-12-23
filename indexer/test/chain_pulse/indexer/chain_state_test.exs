defmodule ChainPulse.Indexer.ChainStateTest do
  use ExUnit.Case, async: false

  alias ChainPulse.Indexer.{ChainState, Store}
  alias ChainpulseIndexer.Repo
  alias Ecto.Adapters.SQL.Sandbox

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end

  defp save(number) do
    block = %{number: number, hash: "0x#{number}", timestamp: DateTime.utc_now()}
    {:ok, _} = Store.save_block(block, [])
  end

  test "starts empty and disconnected" do
    start_supervised!(ChainState)

    assert ChainState.last_block() == nil
    refute ChainState.connected?()
  end

  test "updates and returns the last block, never going back" do
    start_supervised!(ChainState)

    ChainState.set_last_block(10)
    assert ChainState.last_block() == 10

    ChainState.set_last_block(9)
    assert ChainState.last_block() == 10
  end

  test "loads the last block saved without gaps" do
    Enum.each([5, 6, 8], &save/1)
    start_supervised!(ChainState)

    assert ChainState.last_block() == 6
  end

  test "resumes from the start block while it is missing" do
    save(8)

    assert Store.last_contiguous_block(5) == 4
    assert Store.last_contiguous_block(8) == 8
  end
end
