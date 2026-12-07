import {typedBeforeBox} from "./picker"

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

  const held = {Meta: "metaKey", Control: "ctrlKey"}
  const chord = e => !e.altKey && !e.shiftKey && bindings.find(b => b.mod && b.key === e.key &&
    Object.entries(held).every(([mod, flag]) => e[flag] === (b.mod === mod)))

  return {
    key(e) {
      const editing = e.target.closest?.("input, textarea, select, [contenteditable]:not([contenteditable='false']), [role='textbox']")
      const chordBinding = chord(e)
      if (e.defaultPrevented || e.isComposing || (!chordBinding && (e.ctrlKey || e.altKey || e.metaKey))) { reset(); return }
      if (editing && e.key !== "Escape") { reset(); return }
      if (hook.sheetOpen()) { reset(); return }
      const picking = ["picker_open", "picker_over_peek"].includes(hook.state)
      if (picking && e.key !== "Escape") {
        reset()
        // Keys typed after / and before the box has joined go to the box when it mounts.
        if (!e.ctrlKey && !e.metaKey && !document.getElementById("picker-input")) {
          if (e.key.length === 1) typedBeforeBox.text += e.key
          else if (e.key === "Enter") typedBeforeBox.enter = e.shiftKey ? "peek" : "open"
          else return
          e.preventDefault()
          e.stopImmediatePropagation()
        }
        return
      }
      const prefix = state === "go" ? "g" : null
      const binding = chordBinding ||
        bindings.find(b => b.key === e.key && b.prefix === prefix && !b.mod) ||
        (e.key === "Escape" ? bindings.find(b => b.action === "escape") : null)
      step(binding?.action === "prefix" ? "prefix" : "key")
      if (!binding) return
      const action = binding.action
      if ((action === "open" || action === "peek") && e.target.closest?.(nativeControls)) return
      const panel = hook.topPanel()
      if (panel && ["down", "up", "open", "peek"].includes(action)) return
      if (action === "picker" && panel && panel.id !== "peek-panel") return
      if (action === "escape") {
        if (panel || picking) hook.onPanel({detail: {event: "escape"}})
        else if (document.getElementById("card-panel")) hook.pushEvent("close-panel", {})
        else return
      } else if (action === "keys" || action === "picker") {
        if (action === "picker") Object.assign(typedBeforeBox, {text: "", enter: null})
        hook.onPanel({detail: {event: action}})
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
