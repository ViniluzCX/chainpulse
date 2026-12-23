defmodule ChainPulse.Indexer.EventProcessorTest do
  use ExUnit.Case, async: false

  import Mox

  alias ChainPulse.Indexer.{ChainState, EventProcessor, RPCMock, Store, TransferLog}
  alias ChainpulseIndexer.{Balance, Block, Repo, Transfer}
  alias Ecto.Adapters.SQL.Sandbox

  @zero "0x" <> String.duplicate("0", 40)
  @alice "0x" <> String.duplicate("a", 40)
  @bob "0x" <> String.duplicate("b", 40)
  @max_uint256 Integer.pow(2, 256) - 1

  setup :set_mox_global
  setup :verify_on_exit!

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)

    start_supervised!(ChainState)
    start_supervised!({EventProcessor, retry_delay: 10})
    :ok
  end

  defp topic("0x" <> address), do: "0x" <> String.duplicate("0", 24) <> address

  defp log(from, to, value, log_index) do
    data = value |> Integer.to_string(16) |> String.pad_leading(64, "0")

    %{
      "topics" => [TransferLog.topic(), topic(from), topic(to)],
      "data" => "0x" <> data,
      "transactionHash" => "0x" <> String.duplicate("c", 64),
      "logIndex" => "0x" <> Integer.to_string(log_index, 16)
    }
  end

  defp stub_node(hash, logs) do
    stub(RPCMock, :get_block, fn _number ->
      {:ok, %{"hash" => hash, "timestamp" => "0x65000000"}}
    end)

    stub(RPCMock, :get_logs, fn %{blockHash: ^hash} -> {:ok, logs} end)
  end

  defp process(number) do
    reference = Broadway.test_message(EventProcessor, number)
    assert_receive {:ack, ^reference, successful, failed}
    {successful, failed}
  end

  defp balance(address) do
    case Repo.get(Balance, address) do
      nil -> nil
      balance -> Decimal.to_integer(balance.balance)
    end
  end

  test "decodes a Transfer log" do
    assert TransferLog.decode(log(@alice, @bob, @max_uint256, 3)) ==
             {:ok,
              %{
                tx_hash: "0x" <> String.duplicate("c", 64),
                log_index: 3,
                from_address: @alice,
                to_address: @bob,
                value: @max_uint256
              }}

    assert TransferLog.decode(%{"topics" => []}) == {:error, :not_a_transfer}
  end

  test "saves block, transfers and exact balances" do
    stub_node("0x01", [log(@zero, @alice, @max_uint256, 0), log(@alice, @bob, 1, 1)])

    assert {[_], []} = process(1)

    assert Repo.get!(Block, 1).hash == "0x01"
    assert Repo.aggregate(Transfer, :count) == 2
    assert balance(@alice) == @max_uint256 - 1
    assert balance(@bob) == 1
    assert balance(@zero) == nil
    assert ChainState.last_block() == 1
  end

  test "does not count a block twice" do
    stub_node("0x01", [log(@zero, @alice, 100, 0)])

    process(1)
    process(1)

    assert balance(@alice) == 100
  end

  test "undoes the transfers of a replaced block" do
    stub_node("0x01", [log(@zero, @alice, 100, 0)])
    process(1)

    stub_node("0x02", [log(@zero, @bob, 40, 0)])
    process(1)

    assert balance(@alice) == 0
    assert balance(@bob) == 40
    assert Repo.get!(Block, 1).hash == "0x02"
    assert Repo.aggregate(Transfer, :count) == 1
  end

  test "rolls back everything when one write fails" do
    block = %{number: 1, hash: "0x01", timestamp: DateTime.utc_now()}

    transfer = %{
      tx_hash: "0x01",
      log_index: 0,
      from_address: @alice,
      to_address: String.duplicate("x", 43),
      value: 1
    }

    assert_raise Postgrex.Error, fn -> Store.save_block(block, [transfer]) end
    assert Repo.aggregate(Block, :count) == 0
    assert Repo.aggregate(Transfer, :count) == 0
    assert balance(@alice) == nil
  end

  test "retries a failed block" do
    test_pid = self()

    expect(RPCMock, :get_block, fn 7 -> {:error, :timeout} end)

    expect(RPCMock, :get_block, fn 7 ->
      {:ok, %{"hash" => "0x07", "timestamp" => "0x65000000"}}
    end)

    expect(RPCMock, :get_logs, fn _filter ->
      send(test_pid, :retried)
      {:ok, []}
    end)

    send(EventProcessor.producer(), {:publish, [7]})

    assert_receive :retried, 1_000
  end
end
