// The go-to picker's box. The list, the match and the selection live on the board
// (ForemanWeb.PickerLive); this sends the keys the box does not type.
export const typedBeforeBox = {text: "", enter: null}

export const PickerBox = {
  mounted() {
    this.input = document.getElementById("picker-input")
    this.input.focus()
    const {text, enter} = typedBeforeBox
    Object.assign(typedBeforeBox, {text: "", enter: null})
    const early = this.chipTypedBeforeBox(text)
    if (early) {
      this.pushEvent("chip", {key: early, box: true})
    } else if (text) {
      this.input.value = text
      this.input.dispatchEvent(new Event("input", {bubbles: true}))
    }
    if (enter) this.pushEvent(enter, {})
    this.onKey = e => {
      if (e.isComposing || e.altKey || e.metaKey) return
      const ctrl = e.ctrlKey
      const by = e.key === "ArrowDown" && !ctrl || ctrl && e.key === "n" ? 1
        : e.key === "ArrowUp" && !ctrl || ctrl && e.key === "p" ? -1 : 0
      if (by) {
        e.preventDefault()
        this.pushEvent("move", {by})
      } else if (ctrl) {
        return
      } else if (e.key === "Enter") {
        e.preventDefault()
        this.pushEvent(e.shiftKey ? "peek" : "open", {})
      } else if (e.key === " " && this.chipKey()) {
        e.preventDefault()
        const key = this.chipKey()
        this.input.value = ""
        this.pushEvent("chip", {key, box: true})
      } else if (e.key === "Backspace" && this.input.value === "" && this.el.dataset.chip) {
        e.preventDefault()
        this.pushEvent("clear-chip", {})
      }
    }
    this.input.addEventListener("keydown", this.onKey)
  },
  // A chip key then Space, typed after / and before the box joined.
  chipTypedBeforeBox(text) {
    const key = text.toLowerCase()
    return key.length === 2 && key[1] === " " && this.el.dataset.chips.includes(key[0]) ? key[0] : null
  },
  // A chip key (`w`, `d`, `k` or `i`) alone in the box, the caret after it.
  chipKey() {
    const value = this.input.value.toLowerCase()
    const caretAtEnd = this.input.selectionStart === this.input.value.length
    return value.length === 1 && caretAtEnd && this.el.dataset.chips.includes(value) ? value : null
  },
  destroyed() { this.input.removeEventListener("keydown", this.onKey) }
}

// Keeps the selected row in view.
export const PickerList = {
  mounted() { this.reveal() },
  updated() { this.reveal() },
  reveal() { this.el.querySelector('[aria-selected="true"]')?.scrollIntoView({block: "nearest"}) }
}
