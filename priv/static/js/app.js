(function () {
  "use strict";

  function onReady(callback) {
    if (document.readyState === "loading") {
      document.addEventListener("DOMContentLoaded", callback);
    } else {
      callback();
    }
  }

  // --- LiveView socket -------------------------------------------------------
  onReady(function () {
    var meta = document.querySelector("meta[name='csrf-token']");
    if (!meta || !window.LiveView || !window.Phoenix) return;

    var liveSocket = new window.LiveView.LiveSocket("/live", window.Phoenix.Socket, {
      params: { _csrf_token: meta.getAttribute("content") },
      reconnectAfterMs: function (tries) {
        return Math.min(250 * Math.pow(2, tries), 8000);
      }
    });

    liveSocket.connect();
    window.liveSocket = liveSocket;
  });

  // --- Password show/hide (progressive enhancement; forms work without JS) ---
  document.addEventListener("click", function (event) {
    var toggle = event.target.closest("[data-password-toggle]");
    if (!toggle) return;

    var input = document.getElementById(toggle.getAttribute("data-password-toggle"));
    if (!input) return;

    var shown = input.type === "password";
    input.type = shown ? "text" : "password";
    toggle.setAttribute("aria-pressed", shown ? "true" : "false");
    toggle.textContent = shown ? "Hide" : "Show";

    var status = document.getElementById(toggle.getAttribute("data-password-status"));
    if (status) status.textContent = shown ? "Password is shown" : "Password is hidden";
  });

  // --- Guard against double submits on the plain HTML forms ------------------
  document.addEventListener("submit", function (event) {
    var form = event.target;
    if (!form.matches || !form.matches("form[data-busy]")) return;

    if (form.dataset.submitting === "true") {
      event.preventDefault();
      return;
    }

    form.dataset.submitting = "true";
    var submit = form.querySelector("button[type=submit]");
    if (submit) {
      submit.disabled = true;
      submit.setAttribute("aria-busy", "true");
    }

    window.setTimeout(function () {
      form.dataset.submitting = "false";
      if (submit) {
        submit.disabled = false;
        submit.removeAttribute("aria-busy");
      }
    }, 4000);
  });
})();
