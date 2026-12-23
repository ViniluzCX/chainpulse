defmodule ChainPulse.Indexer.BlockWatcherTest do
  use ExUnit.Case, async: false

  import Mox

  alias ChainPulse.Indexer.{BlockWatcher, ChainState, RPCMock, Store}
  alias ChainpulseIndexer.Repo
  alias Ecto.Adapters.SQL.Sandbox

  setup :set_mox_global
  setup :verify_on_exit!

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)

    start_supervised!(ChainState)
    stub(RPCMock, :disconnect, fn _connection -> :ok end)
    :ok
  end

  defp stub_connection do
    test_pid = self()

    stub(RPCMock, :connect, fn _url ->
      connection = spawn_link(fn -> Process.sleep(:infinity) end)
      send(test_pid, {:connected, connection})
      {:ok, connection}
    end)

    stub(RPCMock, :subscribe_new_heads, fn ->
      send(test_pid, :subscribed)
      {:ok, "0x1"}
    end)
  end

  defp start_watcher(opts \\ []) do
    test_pid = self()
    defaults = [url: "ws://node", base_backoff: 10, producer: fn -> test_pid end]
    start_supervised!({BlockWatcher, Keyword.merge(defaults, opts)})
  end

  defp new_head(watcher, number) do
    result = %{"number" => "0x" <> Integer.to_string(number, 16)}
    send(watcher, %{"method" => "eth_subscription", "params" => %{"result" => result}})
  end

  test "backs off exponentially up to 30 seconds" do
    assert Enum.map(0..6, &BlockWatcher.backoff/1) ==
             [1_000, 2_000, 4_000, 8_000, 16_000, 30_000, 30_000]
  end

  test "keeps the URL out of status and crash reports" do
    stub_connection()
    watcher = start_watcher(url: "wss://node/v2/secret-key")
    assert_receive :subscribed

    refute inspect(:sys.get_status(watcher)) =~ "secret-key"
  end

  test "reconnects after a failed connection" do
    test_pid = self()
    stub_connection()
    expect(RPCMock, :connect, fn _url -> {:error, :econnrefused} end)

    expect(RPCMock, :connect, fn _url ->
      send(test_pid, :second_attempt)
      {:ok, spawn_link(fn -> Process.sleep(:infinity) end)}
    end)

    start_watcher()

    assert_receive :second_attempt
    assert_receive :subscribed
    assert ChainState.connected?()
  end

  test "reconnects when the connection process dies" do
    stub_connection()
    start_watcher()
    assert_receive {:connected, connection}

    Process.exit(connection, :kill)

    assert_receive {:connected, new_connection}
    assert new_connection != connection
  end

  test "reconnects when blocks stop arriving" do
    stub_connection()
    start_watcher(head_timeout: 20)

    assert_receive {:connected, _first}
    assert_receive {:connected, _second}
  end

  test "publishes the blocks missed since the last one" do
    stub_connection()
    watcher = start_watcher()
    assert_receive :subscribed

    new_head(watcher, 10)
    assert_receive {:publish, 10..10//1}

    new_head(watcher, 13)
    assert_receive {:publish, 11..13//1}

    # Reorg: an already seen height is indexed again.
    new_head(watcher, 12)
    assert_receive {:publish, 12..12//1}
  end

  test "resumes from the database when there is a new pipeline" do
    block = %{number: 5, hash: "0x05", timestamp: DateTime.utc_now()}
    {:ok, _} = Store.save_block(block, [])
    stub_connection()
    watcher = start_watcher()
    assert_receive :subscribed

    new_head(watcher, 8)

    assert_receive {:publish, 6..8//1}
  end
end
