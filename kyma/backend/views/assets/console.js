/* Kyma console: sidebars, confirmations, local times. Loaded in the head. */
(function () {
  "use strict";
  var root = document.documentElement;
  var wide = window.matchMedia("(min-width: 1200px)");

  function read(key) { try { return localStorage.getItem(key); } catch (e) { return null; } }
  function store(key, value) { try { localStorage.setItem(key, value); } catch (e) { /* private mode */ } }

  // before the first paint: no jumping sidebars
  root.classList.toggle("left-collapsed", read("kyma.left") === "collapsed");
  // a small screen would be covered by the right sidebar: open it on request only
  root.classList.toggle("right-collapsed", !wide.matches || read("kyma.right") === "collapsed");

  function showState() {
    [["left", "left-collapsed"], ["right", "right-collapsed"]].forEach(function (s) {
      var collapsed = root.classList.contains(s[1]);
      document.querySelectorAll("[data-toggle-sidebar=" + s[0] + "]").forEach(function (b) {
        b.setAttribute("aria-expanded", String(!collapsed));
        if (b.dataset.expand) {
          b.title = collapsed ? b.dataset.expand : b.dataset.collapse;
          b.setAttribute("aria-label", b.title);
        }
      });
    });
  }

  function toggle(side) {
    var collapsed = root.classList.toggle(side + "-collapsed");
    if (side === "left" || wide.matches) { store("kyma." + side, collapsed ? "collapsed" : "open"); }
    showState();
  }

  // at least one box of a required group
  function requiredGroups(form) {
    form.querySelectorAll("[data-required-group]").forEach(function (group) {
      var boxes = group.querySelectorAll("input[type=checkbox]:not(:disabled)");
      if (boxes.length) {
        boxes[0].setCustomValidity(group.querySelector("input:checked") ? "" : group.dataset.requiredGroup);
      }
    });
  }

  function localTimes(parent) {
    parent.querySelectorAll("time[datetime]").forEach(function (t) {
      var d = new Date(t.dateTime);
      if (!isNaN(d)) { t.textContent = d.toLocaleString(root.lang, { dateStyle: "medium", timeStyle: "short" }); }
    });
  }

  function toast(message) {
    var area = document.getElementById("toasts");
    if (!area) { return; }
    var div = document.createElement("div");
    div.className = "alert alert-danger toast-alert shadow";
    div.setAttribute("role", "alert");
    div.textContent = message;
    area.appendChild(div);
    setTimeout(function () { div.remove(); }, 7000);
  }

  document.addEventListener("DOMContentLoaded", function () {
    showState();
    localTimes(document);
    document.querySelectorAll("form").forEach(function (f) { requiredGroups(f); });
  });

  // a wrong entry in a closed <details> would block the form without a message
  document.addEventListener("invalid", function (e) {
    var box = e.target.closest("details");
    if (box) { box.open = true; }
  }, true);

  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-toggle-sidebar]");
    if (b) { toggle(b.dataset.toggleSidebar); }
  });

  document.addEventListener("keydown", function (e) {
    if (e.altKey && e.code === "BracketLeft") { e.preventDefault(); toggle("left"); }
    if (e.altKey && e.code === "BracketRight") { e.preventDefault(); toggle("right"); }
    if (e.key === "Escape" && !wide.matches && !root.classList.contains("right-collapsed")) { toggle("right"); }
  });

  document.addEventListener("change", function (e) {
    var input = e.target;
    if (input.form) { requiredGroups(input.form); }
    if (input.type === "file" && input.dataset.max) {
      var tooLarge = input.files.length > 0 && input.files[0].size > Number(input.dataset.max);
      input.setCustomValidity(tooLarge ? input.dataset.tooLarge : "");
      input.reportValidity();
    }
  });

  document.addEventListener("submit", function (e) {
    var question = e.target.dataset.confirm;
    if (question && !window.confirm(question)) { e.preventDefault(); }
  });

  document.addEventListener("htmx:afterSwap", function (e) { localTimes(e.target.parentNode || document); });
  document.addEventListener("htmx:sendError", function () { toast(document.body.dataset.offline); });
  // HX-Trigger: {"kyma-error": "…"}
  document.addEventListener("kyma-error", function (e) { toast(e.detail.value); });
}());
