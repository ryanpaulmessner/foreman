defmodule Foreman.ScratchReplyDelay do
  @moduledoc """
  A reply delay for scratch boards only: the board runs a write command, then holds the HTTP
  reply. `tools/ask-proof.py` uses it to show that the CLI does not lose or repeat an ask
  when the board answers late (fm-y8g.6).

  `config/runtime.exs` sets `:scratch_reply_delay_ms` from `FOREMAN_SCRATCH_REPLY_DELAY_MS`
  in the dev environment only. The delay is then still off unless the endpoint port is not
  4747 and the database is not `foreman_dev`. The live board runs on port 4747 against
  `foreman_dev`, so it never holds a reply, even when the variable is set by mistake.
  """

  @live_port 4747
  @live_database "foreman_dev"

  @doc "The delay in ms for this board's settings; 0 when it is off."
  def ms(settings \\ settings())

  def ms(%{delay_ms: ms, port: port, database: database})
      when is_integer(ms) and ms > 0 and is_integer(port) and port != @live_port and
             is_binary(database) and database != @live_database,
      do: ms

  def ms(_), do: 0

  @doc "Holds the reply of a write command for the configured delay."
  def hold do
    if Application.get_env(:foreman, :scratch_reply_delay_ms) do
      case ms() do
        0 -> :ok
        ms -> Process.sleep(ms)
      end
    end

    :ok
  end

  defp settings do
    %{
      delay_ms: Application.get_env(:foreman, :scratch_reply_delay_ms),
      port: get_in(Application.get_env(:foreman, ForemanWeb.Endpoint, []), [:http, :port]),
      database: Foreman.Repo.config()[:database]
    }
  end
end
