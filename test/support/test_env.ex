defmodule Foreman.TestEnv do
  @moduledoc """
  The suite's board-safe OS environment (fm-txy). A build runs `mix test` inside its own
  pane, so the BEAM inherits that pane (`TMUX`, `TMUX_PANE`), the build's identity
  (`FOREMAN_SESSION` …), the token file and the live board URL. Any process or tmux server
  a test starts inherits them in turn; a launch line run that way once sent
  `foreman session capture` for the build's own pane to the live board and ended it.

  `apply!/0` (called first in `test_helper.exs`) points the board URL at a dead address,
  points the CLI's spool fallback at a database that does not exist, clears the token,
  pane and identity variables, and sets `SHELL` to `/bin/sh` so a `$SHELL -ilc` launch
  line cannot reload them from the user's shell profile. Tests that need a board, token
  or spool pass their own.
  """

  @dead_url "http://127.0.0.1:9"
  @dead_database "foreman_test_no_spool"

  @cleared ~w(
    FOREMAN_TOKEN_FILE FOREMAN_TOKEN FOREMAN_SESSION FOREMAN_PARENT FOREMAN_ACTOR
    FOREMAN_TICKETS FOREMAN_COORDINATOR_WORKDIR FOREMAN_DATABASE_URL DATABASE_URL
    TMUX TMUX_PANE ENV BASH_ENV
  )

  def dead_url, do: @dead_url
  def dead_database, do: @dead_database
  def cleared, do: @cleared

  def apply! do
    Enum.each(@cleared, &System.delete_env/1)
    System.put_env("FOREMAN_URL", @dead_url)
    System.put_env("PGDATABASE", @dead_database)
    System.put_env("SHELL", "/bin/sh")
    :ok
  end
end
