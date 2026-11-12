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
    "@media (prefers-reduced-motion: reduce) { .launcher, .icon { transition: none; } }"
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

  function frameUrl() {
    var params = new URLSearchParams({ visitor: visitorId(), path: location.pathname });
    [["user_id", "userId"], ["name", "name"], ["email", "email"], ["user_hash", "userHash"]].forEach(function (pair) {
      var value = identity[pair[1]];
      if (value !== undefined && value !== null && value !== "") params.set(pair[0], String(value));
    });
    if (Array.isArray(identity.roles) && identity.roles.length) params.set("roles", identity.roles.join(","));
    return origin + "/widget/" + encodeURIComponent(key) + "?" + params.toString();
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
  }

  document.addEventListener("turbo:load", function () { if (root) mount(); });
  document.addEventListener("turbolinks:load", function () { if (root) mount(); });
  document.addEventListener("keydown", function (event) {
    if (event.key === "Escape" && isOpen) {
      setOpen(false);
      launcher.focus();
    }
  });

  if (document.body) start();
  else document.addEventListener("DOMContentLoaded", start);
})();
