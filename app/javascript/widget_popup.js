// The popup page (Widget::PopupsController, and the NPS survey's later steps from
// Widget::NpsResponsesController), inside the hidden iframe loader.js opens on every page
// of the host site. It tells the loader whether there's something to show and where
// ("center" for a popup, "corner" for a survey), how tall it is as it lays out, and when
// the visitor closes it; a survey's thank-you step closes itself (data-auto-close, in ms).
// Nothing here is secret, so it posts to any parent; the loader checks the message comes
// from this iframe.
const card = document.getElementById("popup")
const post = (action, details = {}) => window.parent.postMessage({ type: "hc:popup", action, ...details }, "*")

if (card) {
  const height = () => Math.ceil(card.getBoundingClientRect().height)
  const title = document.querySelector("h1, label")?.textContent.trim() || document.title
  post("show", { height: height(), title, placement: card.dataset.placement || "center" })
  new ResizeObserver(() => post("resize", { height: height() })).observe(card)
  card.querySelector("[data-popup-close]")?.addEventListener("click", () => post("close"))
  document.addEventListener("keydown", (event) => { if (event.key === "Escape") post("close") })
  if (card.dataset.autoClose) setTimeout(() => post("close"), Number(card.dataset.autoClose))
} else {
  post("none")
}
