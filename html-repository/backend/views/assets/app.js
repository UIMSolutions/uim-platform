// HTML5 Application Repository web interface: collapsible sidebars (state in cookies so the
// server renders the page collapsed right away), confirmations, the CSRF
// header of htmx and the right side panel as detail area.
(function () {
  "use strict";
  var body = document.body;
  var base = body.getAttribute("data-base") || "/ui";
  var small = window.matchMedia("(max-width: 991.98px)");

  function remember(name, on) {
    document.cookie = name + "=" + (on ? "1" : "0") + "; path=" + base + "; max-age=31536000; SameSite=Strict";
  }

  function sync() {
    document.querySelectorAll("[data-pl-toggle]").forEach(function (b) {
      var side = b.getAttribute("data-pl-toggle");
      var open = small.matches ? body.classList.contains("pl-" + side + "-open")
        : !body.classList.contains("pl-" + side + "-collapsed");
      b.setAttribute("aria-expanded", open ? "true" : "false");
    });
  }

  function toggle(side) {
    if (small.matches) {
      var other = side === "left" ? "right" : "left";
      body.classList.remove("pl-" + other + "-open");
      body.classList.toggle("pl-" + side + "-open");
    } else {
      remember("pl_" + side, body.classList.toggle("pl-" + side + "-collapsed"));
    }
    sync();
  }

  function openRight() {
    if (small.matches) {
      body.classList.remove("pl-left-open");
      body.classList.add("pl-right-open");
    } else if (body.classList.contains("pl-right-collapsed")) {
      body.classList.remove("pl-right-collapsed");
      remember("pl_right", false);
    }
    sync();
  }

  document.addEventListener("click", function (e) {
    var t = e.target.closest("[data-pl-toggle]");
    if (t) {
      e.preventDefault();
      toggle(t.getAttribute("data-pl-toggle"));
      return;
    }
    if (e.target.closest(".pl-backdrop")) {
      body.classList.remove("pl-left-open", "pl-right-open");
      sync();
      return;
    }
    if (e.target.closest("[data-pl-clear]")) {
      e.preventDefault();
      var d = document.getElementById("aside-detail");
      if (d) d.innerHTML = "";
    }
  });

  document.addEventListener("submit", function (e) {
    var msg = e.target.getAttribute("data-pl-confirm");
    if (msg && !window.confirm(msg)) e.preventDefault();
  });

  // selects of a filter form apply at once; the version of another
  // application is not sent along
  document.addEventListener("change", function (e) {
    if (!e.target.matches("select[data-pl-submit]")) return;
    var reset = document.getElementById(e.target.getAttribute("data-pl-reset") || "");
    if (reset) reset.disabled = true;
    e.target.form.submit();
  });

  // keyboard: Alt+[ toggles the navigation, Alt+] the side panel — by key or
  // by position (German keyboards: Alt+Ü and Alt++); Escape closes overlays
  document.addEventListener("keydown", function (e) {
    if (e.key === "Escape" && small.matches) {
      body.classList.remove("pl-left-open", "pl-right-open");
      sync();
    }
    if (!e.altKey || e.ctrlKey || e.metaKey) return;
    if (e.key === "[" || e.code === "BracketLeft") { e.preventDefault(); toggle("left"); }
    else if (e.key === "]" || e.code === "BracketRight") { e.preventDefault(); toggle("right"); }
  });

  body.addEventListener("htmx:configRequest", function (e) {
    var m = document.querySelector('meta[name="csrf-token"]');
    if (m) e.detail.headers["X-CSRF-Token"] = m.getAttribute("content");
  });

  body.addEventListener("htmx:afterSwap", function (e) {
    if (e.detail.target && e.detail.target.id === "aside-detail") openRight();
  });

  // a refused right toggle (toast instead of the row) restores the checkbox
  body.addEventListener("htmx:afterRequest", function (e) {
    var xhr = e.detail.xhr, elt = e.detail.elt;
    if (xhr && xhr.getResponseHeader("HX-Retarget") && elt && elt.type === "checkbox") elt.checked = !elt.checked;
  });

  // toasts disappear after a while
  var toasts = document.getElementById("toasts");
  if (toasts) {
    new MutationObserver(function () {
      Array.prototype.forEach.call(toasts.children, function (t) {
        if (!t.dataset.plTimer) {
          t.dataset.plTimer = "1";
          setTimeout(function () { t.remove(); }, 7000);
        }
      });
    }).observe(toasts, { childList: true });
  }

  small.addEventListener("change", function () {
    body.classList.remove("pl-left-open", "pl-right-open");
    sync();
  });
  sync();
})();
