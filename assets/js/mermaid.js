import mermaid from "../vendor/mermaid.min.js"

// Mermaid has global configuration. Keep each theme selection and render together.
let queue = Promise.resolve()
let sequence = 0

// Mermaid's color calculations need sRGB, not the board's light-dark()/OKLCH tokens.
function boardTheme(el) {
  const probe = document.createElement("span")
  el.append(probe)
  const canvas = document.createElement("canvas")
  canvas.width = canvas.height = 1
  const context = canvas.getContext("2d", {willReadFrequently: true})
  const color = token => {
    probe.style.color = `var(${token})`
    context.fillStyle = getComputedStyle(probe).color
    context.fillRect(0, 0, 1, 1)
    return "#" + [...context.getImageData(0, 0, 1, 1).data].slice(0, 3)
      .map(channel => channel.toString(16).padStart(2, "0")).join("")
  }
  try {
    const background = color("--background-base")
    const surface = color("--surface")
    const sunken = color("--background-sunken")
    // Composite the translucent dark border onto the diagram's background.
    color("--background-base")
    const border = color("--border-base")
    const text = color("--foreground")
    const line = color("--foreground-softer")
    return {
      darkMode: document.documentElement.dataset.theme === "dark",
      fontFamily: getComputedStyle(el).fontFamily,
      fontSize: getComputedStyle(el).fontSize,
      background,
      primaryColor: surface, primaryTextColor: text, primaryBorderColor: border,
      secondaryColor: sunken, secondaryTextColor: text, secondaryBorderColor: border,
      tertiaryColor: background, tertiaryTextColor: text, tertiaryBorderColor: border,
      lineColor: line, textColor: text,
      mainBkg: surface, nodeBorder: border,
      clusterBkg: sunken, clusterBorder: border,
      edgeLabelBackground: background,
      actorBkg: surface, actorBorder: border, actorTextColor: text, actorLineColor: line,
      signalColor: line, signalTextColor: text,
      labelBoxBkgColor: sunken, labelBoxBorderColor: border, labelTextColor: text,
      loopTextColor: text,
      noteBkgColor: sunken, noteBorderColor: border, noteTextColor: text,
      activationBkgColor: sunken, activationBorderColor: border,
      attributeBackgroundColorOdd: surface, attributeBackgroundColorEven: sunken,
    }
  } finally {
    probe.remove()
  }
}

export const Mermaid = {
  mounted() {
    this.source = this.el.querySelector("pre").textContent
    this.generation = 0
    this.renderDiagram = () => {
      const generation = ++this.generation
      queue = queue.then(async () => {
        if (!this.el.isConnected || generation !== this.generation) return
        const target = document.createElement("div")
        this.el.append(target)
        try {
          mermaid.initialize({
            startOnLoad: false,
            securityLevel: "strict",
            theme: "base",
            themeVariables: boardTheme(this.el),
            suppressErrorRendering: true,
            htmlLabels: false,
            flowchart: {htmlLabels: false},
            dompurifyConfig: {FORBID_TAGS: ["style", "img", "image"]},
            secure: ["secure", "securityLevel", "startOnLoad", "suppressErrorRendering", "maxTextSize", "maxEdges", "theme", "themeVariables", "htmlLabels", "flowchart", "dompurifyConfig"],
          })
          const {svg} = await mermaid.render(`mermaid-svg-${++sequence}`, this.source, target)
          if (this.el.isConnected && generation === this.generation) {
            target.innerHTML = svg
            const diagram = target.querySelector("svg")
            if (diagram?.viewBox.baseVal.width) {
              diagram.style.width = `${diagram.viewBox.baseVal.width}px`
              diagram.style.maxWidth = "none"
              diagram.style.height = "auto"
            }
            this.el.replaceChildren(target)
          } else target.remove()
        } catch (_) {
          target.remove()
          if (!this.el.isConnected || generation !== this.generation) return
          const error = document.createElement("p")
          error.textContent = "Cannot draw diagram. Check the source."
          error.setAttribute("role", "status")
          const source = document.createElement("pre")
          source.textContent = this.source
          this.el.replaceChildren(error, source)
        }
      }).catch(() => {})
    }
    this.observer = new MutationObserver(this.renderDiagram)
    this.observer.observe(document.documentElement, {attributes: true, attributeFilter: ["data-theme"]})
    this.renderDiagram()
  },
  destroyed() {
    ++this.generation
    this.observer.disconnect()
  },
}
