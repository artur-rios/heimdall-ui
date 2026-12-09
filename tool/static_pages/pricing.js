// The static /pricing and home pages' prices, read live from the Heimdall
// API.
//
// tool/build_static_pages.dart copies this file into the web build as
// /static-pages/pricing.js and writes the API's root into each page's <main>
// as data-api-base-url. A page already lists every plan, its limits and its
// listed prices (lib/features/welcome/domain/plans.dart); this replaces a
// price with the API's when GET /api/plans answers with one, and leaves the
// page as it is otherwise: no price from the API, a refusal, a network error
// or JSON that is not the expected shape.
//
// Amounts are formatted as lib/shared/formatting/money_format.dart does:
// minor units, cents only when there are some, a symbol for USD, EUR and GBP
// and the currency's code before the number for any other. Keep the two in
// step.
(function () {
  'use strict';

  var symbols = { USD: '$', EUR: '€', GBP: '£' };

  function groupThousands(count) {
    return String(count).replace(/\B(?=(\d{3})+$)/g, ',');
  }

  function formatMoney(minorUnits, currencyCode) {
    var whole = Math.floor(minorUnits / 100);
    var cents = minorUnits % 100;
    var number = cents === 0
      ? groupThousands(whole)
      : groupThousands(whole) + '.' + (cents < 10 ? '0' : '') + cents;
    var symbol = symbols[currencyCode.toUpperCase()];

    return symbol === undefined ? currencyCode + ' ' + number : symbol + number;
  }

  function isPrice(price) {
    return price !== null &&
      typeof price === 'object' &&
      typeof price.amount === 'number' &&
      Number.isInteger(price.amount) &&
      price.amount >= 0 &&
      typeof price.currencyCode === 'string' &&
      price.currencyCode !== '';
  }

  function show(code, cycle, price, per) {
    if (!isPrice(price)) {
      return;
    }

    var slots = document.querySelectorAll('[data-price="' + code + '.' + cycle + '"]');

    // "<amount> / <period>", the amount and the period in spans of their own
    // so that a page can set them apart, as the home page does.
    for (var i = 0; i < slots.length; i++) {
      var amount = document.createElement('span');
      var period = document.createElement('span');

      amount.className = 'amount';
      amount.textContent = formatMoney(price.amount, price.currencyCode);
      period.className = 'per';
      period.textContent = '/ ' + per;
      slots[i].textContent = '';
      slots[i].appendChild(amount);
      slots[i].appendChild(document.createTextNode(' '));
      slots[i].appendChild(period);
    }
  }

  var main = document.querySelector('main[data-api-base-url]');

  if (main === null || typeof fetch !== 'function') {
    return;
  }

  fetch(main.dataset.apiBaseUrl + '/api/plans', {
    headers: { Accept: 'application/json' },
    credentials: 'omit',
  })
    .then(function (response) {
      return response.ok ? response.json() : null;
    })
    .then(function (body) {
      if (body === null || body.success !== true || !Array.isArray(body.data)) {
        return;
      }

      body.data.forEach(function (plan) {
        if (plan === null || typeof plan !== 'object' || typeof plan.code !== 'string' ||
            !/^[a-z0-9-]+$/.test(plan.code)) {
          return;
        }

        show(plan.code, 'monthly', plan.monthlyPrice, 'month');
        show(plan.code, 'yearly', plan.yearlyPrice, 'year');
      });
    })
    .catch(function () {
      // The page keeps its listed prices.
    });
})();
