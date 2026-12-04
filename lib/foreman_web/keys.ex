defmodule ForemanWeb.Keys do
  @moduledoc "Page navigation for the board key handler."
  import Phoenix.LiveView

  def mount(socket), do: attach_hook(socket, :board_keys, :handle_event, &event/3)
  @pages for binding <- Foreman.Keys.bindings(), binding.prefix == "g", do: binding.action

  defp event("board-key", %{"action" => path}, socket) when path in @pages,
    do: {:halt, push_navigate(socket, to: path)}

  defp event("board-key", %{"action" => "next"}, socket) do
    cards =
      Foreman.Requests.pending_visible() |> ForemanWeb.NeedsYouLive.grouped() |> Enum.map(& &1.id)

    sessions = ForemanWeb.SessionsLive.page_order()
    uri = URI.parse(socket.assigns.panels_uri)
    query = URI.decode_query(uri.query || "")

    current =
      case uri.path do
        "/needs-you" -> query["card"] && {:card, query["card"]}
        "/sessions" -> socket.assigns.panels.id && {:session, socket.assigns.panels.id}
        _ -> nil
      end

    socket =
      case Foreman.NextTarget.next(cards, sessions, current) do
        {:card, id} -> open(socket, "/needs-you?card=#{id}")
        {:session, id} when uri.path == "/sessions" -> ForemanWeb.Panels.peek(socket, id)
        {:session, id} -> push_navigate(socket, to: "/sessions?peek=#{id}")
        nil -> socket
      end

    {:halt, socket}
  end

  defp event("board-key", %{"action" => "open", "href" => href}, socket) do
    valid? =
      Regex.match?(~r{\A/sessions/[a-zA-Z0-9-]+\z|\A/needs-you\?card=[a-zA-Z0-9-]+\z}, href)

    {:halt, if(valid?, do: open(socket, href), else: socket)}
  end

  defp event("board-key", _, socket), do: {:halt, socket}
  defp event(_, _, socket), do: {:cont, socket}

  @doc "Goes to a page, a session or a card; a card on Needs you opens in place."
  def open(socket, href, opts \\ []) do
    if URI.parse(socket.assigns.panels_uri).path == "/needs-you" and
         String.starts_with?(href, "/needs-you?") do
      %{"card" => id} = URI.decode_query(URI.parse(href).query)
      ForemanWeb.NeedsYouLive.open_from_drawer(socket, id, opts)
    else
      push_navigate(socket, to: href)
    end
  end
end
