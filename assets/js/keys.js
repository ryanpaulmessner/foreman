export function boardKeys(hook) {
  const bindings = JSON.parse(hook.el.dataset.keys)
  const machine = JSON.parse(hook.el.dataset.keyMachine)
  let state = "ready", highlighted = null
  const step = event => { state = machine[state][event] }
  const rows = () => [...document.querySelectorAll("[data-key-row]")]
    .filter(el => el.getClientRects().length && !el.closest("[hidden], [inert]"))
  const paint = () => {
    document.querySelectorAll("[data-key-highlight]").forEach(el => el.removeAttribute("data-key-highlight"))
    const row = rows().find(el => el.id === highlighted)
    if (row) row.setAttribute("data-key-highlight", "true")
  }
  const observer = new MutationObserver(paint)
  observer.observe(document.body, {subtree: true, childList: true, attributes: true, attributeFilter: ["hidden", "data-key-row"]})
  const reset = () => step("reset")
  document.addEventListener("focusin", reset)
  window.addEventListener("blur", reset)

  const nativeControls = "a[href], button, summary, audio[controls], video[controls], " +
    "[role='button'], [role='link'], [role='menuitem'], [role='tab'], [role='checkbox'], [role='radio'], " +
    "[role='switch'], [role='option'], [role='combobox'], [tabindex]:not([tabindex='-1']):not([data-key-row])"

  return {
    key(e) {
      if (e.defaultPrevented || e.isComposing || e.ctrlKey || e.altKey || e.metaKey) { reset(); return }
      const editing = e.target.closest?.("input, textarea, select, [contenteditable]:not([contenteditable='false']), [role='textbox']")
      if (editing && e.key !== "Escape") { reset(); return }
      if (hook.sheetOpen()) { reset(); return }
      const prefix = state === "go" ? "g" : null
      const binding = bindings.find(b => b.key === e.key && b.prefix === prefix) ||
        (e.key === "Escape" ? bindings.find(b => b.action === "escape") : null)
      step(binding?.action === "prefix" ? "prefix" : "key")
      if (!binding) return
      const action = binding.action
      if ((action === "open" || action === "peek") && e.target.closest?.(nativeControls)) return
      const panel = hook.topPanel()
      if (panel && ["down", "up", "open", "peek"].includes(action)) return
      if (action === "escape") {
        if (panel) hook.onPanel({detail: {event: "escape"}})
        else if (document.getElementById("card-panel")) hook.pushEvent("close-panel", {})
        else return
      } else if (action === "keys") {
        hook.onPanel({detail: {event: "keys"}})
      } else if (action === "down" || action === "up") {
        const list = rows(), index = list.findIndex(el => el.id === highlighted)
        const next = index < 0 ? 0 : Math.max(0, Math.min(list.length - 1, index + (action === "down" ? 1 : -1)))
        if (!list[next]) return
        highlighted = list[next].id
        paint()
        list[next].scrollIntoView({block: "nearest"})
      } else if (action === "open" || action === "peek") {
        const row = rows().find(el => el.id === highlighted)
        if (!row) return
        if (action === "peek") {
          if (!row.dataset.keyPeek) return
          hook.onPanel({detail: {event: "peek", id: row.dataset.keyPeek}})
        } else {
          hook.pushEvent("board-key", {action: "open", href: row.dataset.keyRow})
        }
      } else if (action !== "prefix") {
        hook.pushEvent("board-key", {action})
      }
      e.preventDefault()
      e.stopImmediatePropagation()
    },
    destroy() {
      observer.disconnect()
      document.removeEventListener("focusin", reset)
      window.removeEventListener("blur", reset)
    }
  }
}
