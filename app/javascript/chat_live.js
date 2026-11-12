// Live chat behaviour shared by the widget's Support tab and the Inbox. Messages themselves arrive
// as Turbo page refreshes (see Chat); this adds what a refresh can't:
// - "… is typing", over TypingChannel, for the chat element with data-typing-token
// - Enter sends, Shift+Enter starts a new line ([data-chat-input], also the Ask AI box), and the box clears once sent
// - saved replies and suggestions fill the box ([data-chat-insert]), and filter as you type ([data-chat-filter])
// - in the Inbox, the unread count in the tab title, desktop notifications and a presence heartbeat
import { cable } from "@hotwired/turbo-rails"

const TYPING_SENT_EVERY = 2000
const TYPING_SHOWN_FOR = 4000
let subscription = null
let token = null
let lastTypingSent = 0
let hideTyping = null

function connectTyping() {
  const next = document.querySelector("[data-typing-token]")?.dataset.typingToken || null
  if (next === token) return
  subscription?.unsubscribe()
  subscription = null
  token = next
  if (!next) return
  cable.subscribeTo({ channel: "TypingChannel", token: next }, { received: showTyping }).then((created) => {
    if (token === next) subscription = created
    else created.unsubscribe()
  })
}

function showTyping({ name }) {
  const indicator = document.getElementById("typing")
  if (!indicator) return
  indicator.querySelector("[data-typing-name]").textContent = name || "Someone"
  indicator.hidden = false
  clearTimeout(hideTyping)
  hideTyping = setTimeout(() => { indicator.hidden = true }, TYPING_SHOWN_FOR)
}

function insertText(text) {
  const input = document.querySelector("[data-chat-input]")
  if (!input) return
  input.value = input.value.trim() ? `${input.value.trimEnd()}\n${text}` : text
  input.focus()
  input.setSelectionRange(input.value.length, input.value.length)
  input.closest("details")?.removeAttribute("open")
}

// The Inbox: "(3) Inbox" in the tab, and a desktop notification when the count goes up while the tab is hidden.
function updateUnread() {
  const badge = document.getElementById("inbox_unread")
  if (!badge) return
  const count = Number(badge.dataset.count)
  document.title = document.title.replace(/^\(\d+\) /, "")
  if (count > 0) document.title = `(${count}) ${document.title}`
  const previous = Number(sessionStorage.getItem("inbox-unread") ?? count)
  sessionStorage.setItem("inbox-unread", count)
  if (count > previous && document.hidden && window.Notification?.permission === "granted") {
    new Notification("New message in the Inbox", { body: `${count} chat${count === 1 ? "" : "s"} waiting for a reply`, tag: "inbox" })
  }
}

// The text box is permanent (it keeps a draft through live refreshes), so its placeholder comes from the
// form, which does follow the chat's state ("Reply to …" or "Add a note …").
function syncPlaceholder() {
  document.querySelectorAll("form[data-chat-placeholder]").forEach((form) => {
    const input = form.querySelector("[data-chat-input]")
    if (input) input.placeholder = form.dataset.chatPlaceholder
  })
}

function refresh() {
  connectTyping()
  updateUnread()
  syncPlaceholder()
}

document.addEventListener("turbo:load", refresh)
document.addEventListener("turbo:morph", refresh)

document.addEventListener("input", (event) => {
  if (event.target.matches("[data-chat-input]") && subscription && Date.now() - lastTypingSent > TYPING_SENT_EVERY) {
    lastTypingSent = Date.now()
    subscription.perform("typing")
  }
  if (event.target.matches("[data-chat-filter]")) {
    const term = event.target.value.trim().toLowerCase()
    event.target.closest("details").querySelectorAll("[data-chat-insert]").forEach((button) => {
      button.closest("li").hidden = term !== "" && !button.textContent.toLowerCase().includes(term)
    })
  }
})

document.addEventListener("keydown", (event) => {
  if (!event.target.matches("[data-chat-input]") || event.key !== "Enter" || event.shiftKey || event.isComposing) return
  event.preventDefault()
  if (event.target.value.trim()) event.target.form.requestSubmit()
})

document.addEventListener("click", (event) => {
  const button = event.target.closest("[data-chat-insert]")
  if (button) insertText(button.dataset.chatInsert)
  if (event.target.closest("[data-chat-notify]")) window.Notification?.requestPermission()
})

document.addEventListener("turbo:submit-end", (event) => {
  if (event.detail.success) event.target.querySelector("[data-chat-input]")?.form.reset()
})

// The widget's offline/online status reads when teammates last had the Inbox open.
setInterval(() => {
  const url = document.getElementById("inbox_unread")?.dataset.heartbeatUrl
  if (url && !document.hidden) {
    fetch(url, { method: "POST", headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content } })
  }
}, 60_000)
