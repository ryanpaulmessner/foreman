export const PaneOutput = {
  mounted() {
    this.onVisibility = () => this.pushEvent("output-visibility", {
      visible: document.visibilityState === "visible",
      focused: document.hasFocus()
    })
    document.addEventListener("visibilitychange", this.onVisibility)
    window.addEventListener("focus", this.onVisibility)
    window.addEventListener("blur", this.onVisibility)
    this.onVisibility()
    this.pin()
  },
  reconnected() { this.onVisibility() },
  beforeUpdate() {
    const body = this.body()
    this.atEnd = !body || body.scrollHeight - body.scrollTop - body.clientHeight < 24
  },
  updated() { if (this.atEnd) this.pin() },
  destroyed() {
    document.removeEventListener("visibilitychange", this.onVisibility)
    window.removeEventListener("focus", this.onVisibility)
    window.removeEventListener("blur", this.onVisibility)
  },
  body() { return this.el.querySelector("[data-scroll-end]") },
  pin() {
    const body = this.body()
    if (body) body.scrollTop = body.scrollHeight
  }
}
