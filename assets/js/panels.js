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
