import {boardKeys} from "./keys"

export const Panels = {
  mounted() {
    this.table = JSON.parse(this.el.dataset.machine)
    this.state = this.el.dataset.state
    this.onPanel = e => {
      const {event, id} = e.detail
      if (!this.table[this.state]?.[event]) return
      if (event === "peek" && location.pathname === `/sessions/${id}`) return
      this.opener = document.activeElement
      this.state = this.table[this.state][event]
      this.pushEvent("panels", {event, id})
    }
    this.keys = boardKeys(this)
    this.onKey = e => {
      this.keys.key(e)
      if (e.defaultPrevented) return
      const panel = this.topPanel()
      if (!panel) return
      // Fluxon's sheets own their Esc when above us.
      if (this.sheetOpen()) return
      if (e.key === "Tab") {
        const items = [...panel.querySelectorAll('a[href], button:not([disabled]), input:not([disabled]), [tabindex="0"]')]
          .filter(el => el.getClientRects().length)
        const first = items[0] || panel, last = items.at(-1) || panel
        if (e.shiftKey && (document.activeElement === panel || document.activeElement === first || !panel.contains(document.activeElement))) {
          e.preventDefault(); last.focus()
        } else if (!e.shiftKey && (document.activeElement === last || !panel.contains(document.activeElement))) {
          e.preventDefault(); first.focus()
        }
      }
    }
    this.onFocus = e => {
      const panel = this.topPanel()
      if (panel && !this.sheetOpen() && !panel.contains(e.target)) this.focusIn(panel)
    }
    window.addEventListener("foreman:panels", this.onPanel)
    window.addEventListener("keydown", this.onKey, true)
    document.addEventListener("focusin", this.onFocus)
    this.sync()
  },
  sheetOpen() {
    return [...document.querySelectorAll('[data-part="dialog-wrapper"][data-open="true"]')]
      .some(el => el.getClientRects().length)
  },
  topPanel() {
    return this.el.querySelector("#keys-panel") || this.el.querySelector("#picker-panel") ||
      this.el.querySelector("#peek-panel")
  },
  focusIn(panel) { (panel.querySelector("[data-panel-focus]") || panel).focus() },
  updated() { this.sync() },
  sync() {
    this.state = this.el.dataset.state
    this.focusStack ||= []
    const ids = ["peek-panel", "picker-panel", "keys-panel"].filter(id => this.el.querySelector(`#${id}`))
    while (this.focusStack.length && !ids.includes(this.focusStack.at(-1).id)) {
      const {opener} = this.focusStack.pop()
      if (opener?.isConnected) opener.focus()
    }
    for (const id of ids) {
      if (this.focusStack.some(entry => entry.id === id)) continue
      const panel = this.el.querySelector(`#${id}`)
      // Focus may already be inside the new panel (its box focuses itself on mount).
      const opener = panel.contains(document.activeElement) ? this.opener : document.activeElement
      this.focusStack.push({id, opener})
      if (!panel.contains(document.activeElement)) this.focusIn(panel)
    }
  },
  destroyed() {
    this.keys.destroy()
    window.removeEventListener("foreman:panels", this.onPanel)
    window.removeEventListener("keydown", this.onKey, true)
    document.removeEventListener("focusin", this.onFocus)
  }
}

export const PeekOutput = {
  mounted() {
    this.onVisibility = () => this.pushEvent("peek-visibility", {
      visible: document.visibilityState === "visible",
      focused: document.hasFocus()
    })
    document.addEventListener("visibilitychange", this.onVisibility)
    window.addEventListener("focus", this.onVisibility)
    window.addEventListener("blur", this.onVisibility)
    this.onVisibility()
    this.atEnd = true
    this.resize = new ResizeObserver(() => this.fit())
    this.resize.observe(this.el)
    this.resize.observe(this.el.querySelector("header"))
    this.fit()
  },
  reconnected() { this.onVisibility() },
  beforeUpdate() {
    const body = this.el.querySelector("#peek-output-body")
    this.atEnd = !body || body.scrollHeight - body.scrollTop - body.clientHeight < 24
  },
  updated() { this.fit() },
  fit() {
    const body = this.el.querySelector("#peek-output-body")
    if (!body) return
    const output = this.el.querySelector("#peek-output")
    const head = output.querySelector(".bb-term-head")
    const style = getComputedStyle(body)
    const line = parseFloat(style.lineHeight)
    const padding = parseFloat(style.paddingTop) + parseFloat(style.paddingBottom)
    const outputStyle = getComputedStyle(output)
    const available = output.clientHeight - parseFloat(outputStyle.paddingTop) -
      parseFloat(outputStyle.paddingBottom) - (head?.getBoundingClientRect().height || 0)
    // A whole number of lines keeps the first visible line intact at the bottom.
    body.style.height = `${Math.max(0, Math.floor((available - padding) / line)) * line + padding}px`
    if (this.atEnd) body.scrollTop = body.scrollHeight
  },
  destroyed() {
    this.resize.disconnect()
    document.removeEventListener("visibilitychange", this.onVisibility)
    window.removeEventListener("focus", this.onVisibility)
    window.removeEventListener("blur", this.onVisibility)
  }
}
