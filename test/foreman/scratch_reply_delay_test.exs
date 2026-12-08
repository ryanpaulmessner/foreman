defmodule Foreman.ScratchReplyDelayTest do
  use ForemanWeb.ConnCase, async: false
  alias Foreman.{Overlay, ScratchReplyDelay}

  @scratch %{delay_ms: 5_000, port: 4848, database: "foreman_ask_proof_preview"}

  test "the delay is on only for a scratch port and database" do
    assert ScratchReplyDelay.ms(@scratch) == 5_000
    assert ScratchReplyDelay.ms(%{@scratch | port: 4747}) == 0
    assert ScratchReplyDelay.ms(%{@scratch | database: "foreman_dev"}) == 0
    assert ScratchReplyDelay.ms(%{@scratch | port: nil}) == 0
    assert ScratchReplyDelay.ms(%{@scratch | database: nil}) == 0
    assert ScratchReplyDelay.ms(%{@scratch | delay_ms: nil}) == 0
    assert ScratchReplyDelay.ms(%{@scratch | delay_ms: 0}) == 0
  end

  describe "on the command endpoint" do
    setup do
      path = Path.join(System.tmp_dir!(), "foreman-token-#{System.unique_integer([:positive])}")
      File.write!(path, "test-only-token-long\n")
      Application.put_env(:foreman, :token_file, path)
      Application.put_env(:foreman, :scratch_reply_delay_ms, 1_000)

      on_exit(fn ->
        File.rm!(path)
        Application.delete_env(:foreman, :token_file)
        Application.delete_env(:foreman, :scratch_reply_delay_ms)
      end)

      Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])

      {:ok, config} =
        Foreman.Config.parse_layers([{"defaults", File.read!("priv/foreman.defaults.toml")}])

      repos = [%{"key" => "sample", "path" => "/tmp/sample", "enabled" => true}]

      Foreman.Repo.insert_all("board_config", [
        %{
          id: 1,
          config: Map.put(config, "repos", repos),
          source: "test",
          discovered: [],
          loaded_at: DateTime.utc_now()
        }
      ])

      :ok
    end

    test "a write is saved and its reply held; a read is not held", %{conn: conn} do
      conn = put_req_header(conn, "authorization", "Bearer test-only-token-long")
      id = Ecto.UUID.generate()

      ask = %{
        action: "ask",
        repo: "sample",
        id: "s-1",
        request_kind: "decision",
        request_id: id,
        facts: Foreman.DecisionFacts.valid(%{"question" => "Which?"})
      }

      {write_us, response} = :timer.tc(fn -> post(conn, "/api/commands", ask) end)
      assert %{"id" => ^id} = json_response(response, 200)
      assert write_us >= 1_000_000
      assert Foreman.Requests.get(id)

      read = %{action: "wait", id: id}
      {read_us, response} = :timer.tc(fn -> post(conn, "/api/commands", read) end)
      assert %{"state" => "pending"} = json_response(response, 200)
      assert read_us < 1_000_000
    end
  end
end
