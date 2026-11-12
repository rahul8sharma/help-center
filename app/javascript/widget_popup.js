// The popup page (Widget::PopupsController), inside the hidden iframe loader.js opens on
// every page of the host site. It tells the loader whether there's a popup to show, how
// tall it is as it lays out, and when the visitor closes it. Nothing here is secret, so
// it posts to any parent; the loader checks the message comes from this iframe.
const popup = document.getElementById("popup")
const post = (action, details = {}) => window.parent.postMessage({ type: "hc:popup", action, ...details }, "*")

if (popup) {
  const height = () => Math.ceil(popup.getBoundingClientRect().height)
  post("show", { height: height(), title: document.querySelector("h1").textContent.trim() })
  new ResizeObserver(() => post("resize", { height: height() })).observe(popup)
  popup.querySelector("[data-popup-close]").addEventListener("click", () => post("close"))
  document.addEventListener("keydown", (event) => { if (event.key === "Escape") post("close") })
} else {
  post("none")
}
