// The static home page's waiting-list form (UI-45), sent to the Heimdall API.
//
// tool/build_static_pages.dart copies this file into the web build as
// /static-pages/waiting-list.js and writes the API's root into the page's
// <main> as data-api-base-url. The form is hidden in the page, since only
// this script can send it, and this shows it. A submit sends
// POST /api/waiting-list with the trimmed address, after the check the app
// made before sending (lib/shared/forms/field_rules.dart, isPlausibleEmail),
// and shows the answer under the button:
//
// - accepted: the API's message, the same for every valid address, so it
//   says nothing about who is listed; the field is cleared;
// - refused: the API's first error, as the app showed it;
// - 429: how long the API asked to wait (Retry-After), worded as
//   lib/core/result/result.dart's describeWait words it;
// - no answer: that the API could not be reached.
//
// What it shows is written as text, never as markup: it comes from the API.
(function () {
  'use strict';

  var invalidAddress = 'Enter a valid email address.';
  var accepted = 'Thanks. If the address is new, a confirmation email is on its way.';
  var unreachable = 'Could not reach Heimdall. Check your connection and try again.';
  var refused = 'Something went wrong. Try again later.';
  var longestWait = 24 * 60 * 60;

  var form = document.getElementById('waiting-list-form');
  var email = document.getElementById('waiting-list-email');
  var status = document.getElementById('waiting-list-status');
  var main = document.querySelector('main[data-api-base-url]');

  if (form === null || email === null || status === null || main === null ||
      typeof fetch !== 'function') {
    return;
  }

  var button = form.querySelector('button[type="submit"]');
  var sending = false;
  // What had the focus when a send began: disabling the field and the button
  // drops it, so it is given back when the answer comes.
  var focused = null;

  function isPlausibleEmail(address) {
    var at = address.indexOf('@');

    return at > 0 && at === address.lastIndexOf('@') && at < address.length - 1;
  }

  function count(amount, unit) {
    return amount === 1 ? '1 ' + unit : amount + ' ' + unit + 's';
  }

  function describeWait(seconds) {
    if (seconds < 60) {
      return count(seconds, 'second');
    }

    if (seconds < 3600) {
      return count(Math.ceil(seconds / 60), 'minute');
    }

    return count(Math.ceil(seconds / 3600), 'hour');
  }

  // Retry-After as whole seconds, held to a day; anything else asks no wait.
  function tooMany(response) {
    var raw = (response.headers.get('Retry-After') || '').trim();
    var seconds = /^[0-9]+$/.test(raw) ? Math.min(Number(raw), longestWait) : 0;

    return 'Too many requests. ' +
      (seconds > 0 ? 'Try again in ' + describeWait(seconds) + '.' : 'Try again later.');
  }

  function firstText(list) {
    return Array.isArray(list) && typeof list[0] === 'string' && list[0] !== ''
      ? list[0]
      : null;
  }

  function show(message, isError) {
    status.textContent = message;

    if (isError) {
      status.setAttribute('data-kind', 'error');
    } else {
      status.removeAttribute('data-kind');
    }
  }

  function setSending(value) {
    if (value) {
      focused = document.activeElement;
    }

    sending = value;
    email.disabled = value;

    if (button !== null) {
      button.disabled = value;
    }

    if (!value && focused !== null && typeof focused.focus === 'function' &&
        (document.activeElement === null || document.activeElement === document.body)) {
      focused.focus();
    }
  }

  function refuse(message, addressIsWrong) {
    if (addressIsWrong) {
      email.setAttribute('aria-invalid', 'true');
    }

    show(message, true);

    if (addressIsWrong) {
      email.focus();
    }
  }

  email.addEventListener('input', function () {
    email.removeAttribute('aria-invalid');
  });

  form.addEventListener('submit', function (event) {
    event.preventDefault();

    if (sending) {
      return;
    }

    var address = email.value.trim();

    if (!isPlausibleEmail(address)) {
      refuse(invalidAddress, true);

      return;
    }

    email.removeAttribute('aria-invalid');
    show('', false);
    setSending(true);

    fetch(main.dataset.apiBaseUrl + '/api/waiting-list', {
      method: 'POST',
      headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
      credentials: 'omit',
      body: JSON.stringify({ email: address }),
    })
      .then(function (response) {
        return response.json()
          .catch(function () {
            return null;
          })
          .then(function (body) {
            return { response: response, body: body };
          });
      })
      .then(function (answer) {
        var response = answer.response;
        var body = answer.body !== null && typeof answer.body === 'object' ? answer.body : {};

        setSending(false);

        if (response.ok && body.success === true) {
          email.value = '';
          show(firstText(body.messages) || accepted, false);

          return;
        }

        if (response.status === 429) {
          refuse(tooMany(response), false);

          return;
        }

        refuse(firstText(body.errors) || refused, response.status === 400);
      })
      .catch(function () {
        setSending(false);
        refuse(unreachable, false);
      });
  });

  form.hidden = false;
})();
