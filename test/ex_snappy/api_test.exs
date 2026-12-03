defmodule ExSnappy.APITest do
  use ExUnit.Case

  import ExUnit.CaptureLog

  setup do
    on_exit(fn -> Application.delete_env(:ex_snappy, :on_error) end)
  end

  defp counting_stub(fun) do
    counter = :counters.new(1, [])

    Req.Test.stub(ExSnappy, fn conn ->
      :counters.add(counter, 1, 1)
      fun.(conn, :counters.get(counter, 1))
    end)

    counter
  end

  test "retries the POST after a transport error" do
    counter =
      counting_stub(fn
        conn, 1 -> Req.Test.transport_error(conn, :closed)
        conn, _ -> Req.Test.text(conn, "OK")
      end)

    assert ExSnappy.API.post("retried", "<html></html>", []) == :ok

    assert :counters.get(counter, 1) == 2
  end

  test "retries the POST after a 503" do
    counter =
      counting_stub(fn
        conn, 1 -> conn |> Plug.Conn.put_status(503) |> Req.Test.text("busy")
        conn, _ -> Req.Test.text(conn, "OK")
      end)

    assert ExSnappy.API.post("retried", "<html></html>", []) == :ok

    assert :counters.get(counter, 1) == 2
  end

  test "logs an error naming the snapshot and reason when every attempt fails" do
    counting_stub(fn conn, _ -> Req.Test.transport_error(conn, :econnrefused) end)

    log =
      capture_log(fn ->
        assert {:error, _} = ExSnappy.API.post("lost snapshot", "<html></html>", [])
      end)

    assert log =~ "[error]"
    assert log =~ "lost snapshot"
    assert log =~ "econnrefused"
  end

  test "logs an error with the status when go-snappy replies with a non-200" do
    counting_stub(fn conn, _ -> conn |> Plug.Conn.put_status(422) |> Req.Test.text("bad") end)

    log =
      capture_log(fn ->
        assert {:error, _} = ExSnappy.API.post("rejected snapshot", "<html></html>", [])
      end)

    assert log =~ "[error]"
    assert log =~ "rejected snapshot"
    assert log =~ "422"
  end

  test "raises when on_error is :raise" do
    Application.put_env(:ex_snappy, :on_error, :raise)
    counting_stub(fn conn, _ -> Req.Test.transport_error(conn, :econnrefused) end)

    error =
      assert_raise ExSnappy.SnapshotError, fn ->
        ExSnappy.API.post("raised snapshot", "<html></html>", [])
      end

    assert Exception.message(error) =~ "raised snapshot"
    assert Exception.message(error) =~ "econnrefused"
  end
end
