defmodule ForemanWeb.RequestCount do
  @moduledoc "Shared authoritative inbox count; mount, notifications and periodic reconciliation."
  import Phoenix.Component
  import Phoenix.LiveView

  def on_mount(:default, _, _, socket) do
    if connected?(socket) do
      Foreman.Events.subscribe()
      Process.send_after(self(), :request_count_tick, 3_000)
    end

    {:cont,
     socket
     |> ForemanWeb.RequestDrawer.mount()
     |> ForemanWeb.Panels.mount()
     |> ForemanWeb.Keys.mount()
     |> refresh()
     |> attach_hook(:request_count_params, :handle_params, fn _, _, socket ->
       {:cont, refresh(socket)}
     end)
     |> attach_hook(:request_count, :handle_info, &handle_info/2)
     |> attach_hook(:notification_sync, :handle_event, fn
       "notification_sync", _, socket ->
         {:halt, %{requests: notification_requests(Foreman.Requests.pending_visible())}, socket}

       "finish_sync", _, socket ->
         {:halt, %{finishes: Foreman.FinishNotifications.browser()}, socket}

       _, _, socket ->
         {:cont, socket}
     end)}
  end

  # When the database does not answer, the count stays as it was.
  def refresh(socket) do
    case pending() do
      {:ok, pending} -> refresh(socket, pending)
      :error -> socket
    end
  end

  defp pending do
    {:ok, Foreman.Requests.pending_visible()}
  rescue
    e -> if Foreman.Repo.unavailable?(e), do: :error, else: reraise(e, __STACKTRACE__)
  end

  defp refresh(socket, pending) do
    count = length(pending)
    socket = push_finishes(socket)

    socket
    |> assign(
      pending_count: count,
      page_title: if(count > 0, do: "(#{count}) foreman", else: "foreman")
    )
    |> push_event("notification_snapshot", %{requests: notification_requests(pending)})
    |> ForemanWeb.RequestDrawer.refresh(pending)
  end

  # The session finish path (sessions-polish decision 8), beside the card path.
  defp push_finishes(socket) do
    push_event(socket, "finish_snapshot", %{finishes: Foreman.FinishNotifications.browser()})
  rescue
    e -> if Foreman.Repo.unavailable?(e), do: socket, else: reraise(e, __STACKTRACE__)
  end

  defp notification_requests(pending) do
    wakes = Foreman.Snoozes.latest_wakes(Enum.map(pending, & &1.id))

    Enum.map(pending, fn request ->
      notification = %{id: request.id, kind: request.kind, ticket: request.bead_id}

      case wakes[request.id] do
        nil ->
          notification

        wake ->
          Map.merge(notification, %{
            id: "#{request.id}:snooze:#{wake.id}",
            title: Foreman.Snoozes.wake_title(request)
          })
      end
    end)
  end

  defp handle_info(:request_count_tick, socket) do
    Process.send_after(self(), :request_count_tick, 3_000)
    {:halt, refresh(socket)}
  end

  defp handle_info({:notification, :foreman_events, _}, socket), do: {:cont, refresh(socket)}
  defp handle_info(_, socket), do: {:cont, socket}
end
