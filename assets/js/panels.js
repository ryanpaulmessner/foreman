// Esc is deliberately separate from future navigation keys: one topmost panel only.
export const Panels = {
  mounted() {
    this.table = JSON.parse(this.el.dataset.machine)
    this.state = this.el.dataset.state
    this.onPanel = e => {
      const {event, id} = e.detail
      if (!this.table[this.state]?.[event]) return
      if (event === "peek" && location.pathname === `/sessions/${id}`) return
      if (event === "peek" && this.state === "page_only") this.opener = document.activeElement
      this.state = this.table[this.state][event]
      this.pushEvent("panels", {event, id})
    }
    this.onKey = e => {
      const panel = this.el.querySelector("#peek-panel")
      if (!panel) return
      // Fluxon's sheets own their Esc when above us.
      if (this.sheetOpen()) return
      if (e.key === "Escape") {
        e.preventDefault()
        e.stopImmediatePropagation()
        this.onPanel({detail: {event: "escape"}})
      } else if (e.key === "Tab") {
        const items = [...panel.querySelectorAll('a[href], button:not([disabled]), [tabindex="0"]')]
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
      const panel = this.el.querySelector("#peek-panel")
      if (panel && !this.sheetOpen() && !panel.contains(e.target)) panel.focus()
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
  updated() { this.sync() },
  sync() {
    this.state = this.el.dataset.state
    const panel = this.el.querySelector("#peek-panel")
    if (panel && !this.open) {
      this.opener ||= document.activeElement
      this.open = true
      panel.focus()
    } else if (!panel && this.open) {
      this.open = false
      if (this.opener?.isConnected) this.opener.focus()
      this.opener = null
    }
  },
  destroyed() {
    window.removeEventListener("foreman:panels", this.onPanel)
    window.removeEventListener("keydown", this.onKey, true)
    document.removeEventListener("focusin", this.onFocus)
  }
}

export const PeekOutput = {
  mounted() {
    this.onVisibility = () => this.pushEvent("peek-visibility", {visible: document.visibilityState === "visible"})
    document.addEventListener("visibilitychange", this.onVisibility)
    this.onVisibility()
    this.pin()
  },
  reconnected() { this.onVisibility() },
  beforeUpdate() {
    const body = this.el.querySelector("#peek-output-body")
    this.atEnd = !body || body.scrollHeight - body.scrollTop - body.clientHeight < 24
  },
  updated() { if (this.atEnd) this.pin() },
  pin() {
    const body = this.el.querySelector("#peek-output-body")
    if (body) body.scrollTop = body.scrollHeight
  },
  destroyed() { document.removeEventListener("visibilitychange", this.onVisibility) }
}
