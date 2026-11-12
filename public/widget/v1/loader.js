/*
 * Help Center widget loader. Add to any page whose origin is in the project's
 * "allowed origins":
 *
 *   <script src="https://HELP_CENTER_HOST/widget/v1/loader.js" data-key="WIDGET_KEY" data-color="#2563eb" async></script>
 *
 * Optionally tell it who the visitor is, computed on your server:
 *   userHash = HMAC-SHA256(identity_secret, userId), or with roles
 *   userHash = HMAC-SHA256(identity_secret, userId + "|" + roles sorted and joined with ",")
 *
 *   window.HelpCenter = window.HelpCenter || function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
 *   HelpCenter("identify", { userId: "42", name: "Ada", email: "ada@example.com", roles: ["exhibitor"], userHash: "..." });
 *
 * Other commands: HelpCenter("open"), HelpCenter("close").
 *
 * On every page view it also asks the help center, in a hidden iframe, whether a popup
 * (an announcement staff wrote) or an NPS survey is due for this visitor: a popup shows
 * centred over a dimmed page, a survey in a card in the corner above the launcher.
 * Call identify before this script runs, so popups meant for some roles find their people.
 */
(function () {
  "use strict";

  var script = document.currentScript;
  // Turbo re-runs <script> tags in a new <body>; one loader per page is enough.
  if (window.__helpCenterLoader || !script) return;
  if (!script.dataset.key) {
    console.warn("HelpCenter: the loader <script> needs a data-key attribute.");
    return;
  }
  window.__helpCenterLoader = true;

  var key = script.dataset.key;
  var color = /^#[0-9a-f]{6}$/i.test(script.dataset.color || "") ? script.dataset.color : "#2563eb";
  var origin = new URL(script.src, location.href).origin;
  var storageKey = "hc_visitor_" + key;
  var VISITOR_FORMAT = /^[A-Za-z0-9-]{16,64}$/;

  var identity = {};
  var fallbackVisitor = null;
  var isOpen = false;
  var root, launcher, panel, frame, frameSrc;
  var popupLayer, popupFrame, popupCheckedFor, popupReturnFocus;

  var CHAT_ICON = '<svg class="icon icon-chat" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 3C6.5 3 2 6.9 2 11.7c0 2.4 1.1 4.6 3 6.2L4.2 21.4a.5.5 0 0 0 .7.6l4-1.9c1 .3 2 .4 3.1.4 5.5 0 10-3.9 10-8.8S17.5 3 12 3Z"/></svg>';
  var CLOSE_ICON = '<svg class="icon icon-close" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" d="M6 6l12 12M18 6 6 18"/></svg>';

  // Everything lives in a shadow root, so the host page's CSS can't reach it.
  var CSS = [
    ":host { all: initial; }",
    ".launcher { position: fixed; right: 20px; bottom: 20px; z-index: 2147483000; display: grid; place-items: center;",
    "  width: 56px; height: 56px; padding: 0; border: 0; border-radius: 50%; background: " + color + "; color: #fff;",
    "  box-shadow: 0 4px 16px rgba(0,0,0,.25); cursor: pointer; transition: transform .15s; }",
    ".launcher:hover { transform: scale(1.06); }",
    ".launcher:focus-visible, .close:focus-visible { outline: 3px solid " + color + "; outline-offset: 3px; }",
    ".icon { grid-area: 1 / 1; width: 28px; height: 28px; transition: opacity .15s, rotate .15s; }",
    ".icon-close { opacity: 0; rotate: -90deg; }",
    ":host(.open) .icon-chat { opacity: 0; rotate: 90deg; }",
    ":host(.open) .icon-close { opacity: 1; rotate: 0deg; }",
    ".panel { position: fixed; right: 20px; bottom: 88px; z-index: 2147483000; display: none; width: 380px;",
    "  height: min(640px, calc(100vh - 108px)); border-radius: 16px; overflow: hidden; background: #fff;",
    "  box-shadow: 0 12px 48px rgba(0,0,0,.25); }",
    ":host(.open) .panel { display: block; }",
    "iframe { display: block; width: 100%; height: 100%; border: 0; }",
    ".close { display: none; }",
    // Phones: the panel takes the whole screen, so the launcher would cover the composer; a close button sits in the header instead.
    "@media (max-width: 480px) {",
    "  .panel { inset: 0; width: auto; height: auto; border-radius: 0; }",
    "  :host(.open) .launcher { display: none; }",
    "  .close { position: absolute; top: 8px; right: 8px; display: grid; place-items: center; width: 36px; height: 36px;",
    "    padding: 0; border: 0; border-radius: 50%; background: rgba(0,0,0,.25); color: #fff; cursor: pointer; }",
    "  .close .icon { width: 20px; height: 20px; opacity: 1; rotate: 0deg; }",
    "}",
    // Popups: a dimmed backdrop over the whole page with the popup's iframe centred on it. The iframe
    // lays out off screen (visibility: hidden) until its page says there is something to show.
    ".popup-layer { position: fixed; inset: 0; z-index: 2147483001; display: grid; place-items: center; padding: 16px;",
    "  background: rgba(17,24,39,.55); visibility: hidden; opacity: 0; transition: opacity .2s; }",
    ".popup-layer.visible { visibility: visible; opacity: 1; }",
    ".popup-card { width: min(460px, 100%); max-height: calc(100vh - 32px); border-radius: 16px; overflow: hidden;",
    "  background: #fff; box-shadow: 0 24px 64px rgba(0,0,0,.35); transform: translateY(8px) scale(.98); transition: transform .2s; }",
    ".popup-layer.visible .popup-card { transform: none; }",
    ".popup-card iframe { height: 0; max-height: calc(100vh - 32px); }",
    // A survey: a card in the corner above the launcher, no backdrop, the page stays usable.
    ".popup-layer.corner { inset: auto 20px 88px auto; display: block; width: min(360px, calc(100vw - 32px)); padding: 0; background: none; }",
    ".popup-layer.corner .popup-card { width: 100%; box-shadow: 0 12px 40px rgba(0,0,0,.22); }",
    "@media (prefers-reduced-motion: reduce) { .launcher, .icon, .popup-layer, .popup-card { transition: none; } }"
  ].join("\n");

  function randomId() {
    if (window.crypto && crypto.randomUUID) return crypto.randomUUID();
    return (Date.now().toString(36) + Math.random().toString(36).slice(2)).padEnd(16, "0");
  }

  // The same visitor id on every page of the host site, so the widget remembers the conversation.
  function visitorId() {
    try {
      var id = localStorage.getItem(storageKey);
      if (!VISITOR_FORMAT.test(id || "")) {
        id = randomId();
        localStorage.setItem(storageKey, id);
      }
      return id;
    } catch (error) {
      // Storage blocked (privacy mode): remember the visitor for this page view only.
      return fallbackVisitor || (fallbackVisitor = randomId());
    }
  }

  // A widget page's URL, with who the visitor is.
  function widgetUrl(page) {
    var params = new URLSearchParams({ visitor: visitorId(), path: location.pathname });
    [["user_id", "userId"], ["name", "name"], ["email", "email"], ["user_hash", "userHash"]].forEach(function (pair) {
      var value = identity[pair[1]];
      if (value !== undefined && value !== null && value !== "") params.set(pair[0], String(value));
    });
    if (Array.isArray(identity.roles) && identity.roles.length) params.set("roles", identity.roles.join(","));
    return origin + "/widget/" + encodeURIComponent(key) + page + "?" + params.toString();
  }

  function frameUrl() { return widgetUrl(""); }

  // Once per page: the help center answers with a popup to show or with nothing, by postMessage.
  function checkPopup() {
    if (popupLayer || popupCheckedFor === location.href) return;
    popupCheckedFor = location.href;
    popupLayer = document.createElement("div");
    popupLayer.className = "popup-layer";
    popupLayer.setAttribute("role", "dialog");
    popupLayer.setAttribute("aria-modal", "true");
    popupLayer.innerHTML = '<div class="popup-card"></div>';
    popupFrame = document.createElement("iframe");
    popupFrame.title = "Announcement";
    // No top navigation; forms only for the NPS survey's answers (posted to the help center itself);
    // a popup's link opens a normal new tab.
    popupFrame.setAttribute("sandbox", "allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox");
    popupFrame.src = widgetUrl("/popup");
    popupLayer.firstChild.appendChild(popupFrame);
    // A click on the backdrop, outside the card, closes it.
    popupLayer.addEventListener("click", function (event) { if (event.target === popupLayer) closePopup(); });
    root.shadowRoot.appendChild(popupLayer);
  }

  function closePopup() {
    if (!popupLayer) return;
    var wasVisible = popupLayer.classList.contains("visible");
    popupLayer.remove();
    popupLayer = popupFrame = null;
    if (wasVisible && popupReturnFocus && popupReturnFocus.isConnected) popupReturnFocus.focus();
  }

  function popupMessage(event) {
    var data = event.data;
    if (!popupFrame || event.source !== popupFrame.contentWindow || event.origin !== origin) return;
    if (!data || data.type !== "hc:popup") return;
    if (data.action === "none" || data.action === "close") return closePopup();
    if (typeof data.height === "number") popupFrame.style.height = Math.max(0, Math.ceil(data.height)) + "px";
    if (data.action === "show") {
      popupLayer.setAttribute("aria-label", String(data.title || "Announcement"));
      var corner = data.placement === "corner";
      popupLayer.classList.toggle("corner", corner);
      // A centred popup is modal and takes focus; a corner survey leaves the visitor where they were.
      if (corner) {
        popupLayer.removeAttribute("aria-modal");
        popupReturnFocus = null;
      }
      var wasVisible = popupLayer.classList.contains("visible");
      popupLayer.classList.add("visible");
      if (!corner && !wasVisible) {
        popupReturnFocus = document.activeElement;
        popupFrame.focus();
      }
    }
  }

  function setOpen(open) {
    isOpen = open;
    root.classList.toggle("open", open);
    launcher.setAttribute("aria-expanded", String(open));
    launcher.setAttribute("aria-label", open ? "Close help" : "Open help");
    if (!open) return;

    if (!frame) {
      frame = document.createElement("iframe");
      frame.title = "Help";
      panel.appendChild(frame);
    }
    // A different URL means the host page changed (Turbo navigation) or the
    // visitor was identified: reload so suggestions and identity are current.
    var src = frameUrl();
    if (src !== frameSrc) frame.src = frameSrc = src;
    frame.focus();
  }

  function build() {
    root = document.createElement("div");
    root.id = "help-center-widget";
    var shadow = root.attachShadow({ mode: "open" });
    shadow.innerHTML =
      "<style>" + CSS + "</style>" +
      '<div class="panel"><button class="close" type="button" aria-label="Close help">' + CLOSE_ICON + "</button></div>" +
      '<button class="launcher" type="button" aria-expanded="false" aria-label="Open help">' + CHAT_ICON + CLOSE_ICON + "</button>";
    panel = shadow.querySelector(".panel");
    launcher = shadow.querySelector(".launcher");
    launcher.addEventListener("click", function () { setOpen(!isOpen); });
    shadow.querySelector(".close").addEventListener("click", function () {
      setOpen(false);
      launcher.focus();
    });
  }

  // Turbo/Turbolinks swap <body> on navigation, which drops the widget; put it back.
  function mount() {
    if (!root) build();
    if (root.isConnected) return;
    document.body.appendChild(root);
    // Moving an iframe reloads it, so point it at the new page straight away.
    frameSrc = null;
    if (isOpen) setOpen(true);
    // A reloaded popup would count another view, so close it; this page gets its own check.
    closePopup();
  }

  function command(name, options) {
    if (name === "identify") {
      identity = Object.assign({}, options);
      if (isOpen) setOpen(true);
    } else if (name === "open") {
      setOpen(true);
    } else if (name === "close") {
      setOpen(false);
    }
  }

  function start() {
    mount();
    var queued = (window.HelpCenter && window.HelpCenter.q) || [];
    window.HelpCenter = command;
    queued.forEach(function (args) { command.apply(null, args); });
    checkPopup();
  }

  function pageChanged() {
    if (!root) return;
    mount();
    checkPopup();
  }

  document.addEventListener("turbo:load", pageChanged);
  document.addEventListener("turbolinks:load", pageChanged);
  window.addEventListener("message", popupMessage);
  document.addEventListener("keydown", function (event) {
    if (event.key === "Escape" && popupLayer) {
      closePopup();
    } else if (event.key === "Escape" && isOpen) {
      setOpen(false);
      launcher.focus();
    }
  });

  if (document.body) start();
  else document.addEventListener("DOMContentLoaded", start);
})();
