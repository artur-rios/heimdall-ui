// The static /pricing and home pages' prices, read live from the Heimdall
// API.
//
// tool/build_static_pages.dart copies this file into the web build as
// /static-pages/pricing.js and writes the API's root into each page's <main>
// as data-api-base-url. A page lists every plan and its limits, with an empty
// slot for each cycle's price (lib/features/welcome/domain/plans.dart); this
// fills a slot with the API's prices when GET /api/plans gives some, and
// leaves it empty otherwise: no price, a refusal, a network error or JSON
// that is not the expected shape.
//
// Prices are formatted as formatPrices in lib/features/plans/domain/plan.dart
// does (FR-CA-18): BRL first, then USD, then any other currency by its code,
// joined by " / ", then the period: "R$ 49,00 / US$ 9.90 per month". Keep
// the two in step.
(function () {
  'use strict';

  function rank(code) {
    return code === 'BRL' ? 0 : code === 'USD' ? 1 : 2;
  }

  function formatPrice(price) {
    var code = price.currencyCode.toUpperCase();
    var whole = String(Math.floor(price.amount / 100));
    var cents = String(price.amount % 100);
    var brl = code === 'BRL';
    var grouped = whole.replace(/\B(?=(\d{3})+$)/g, brl ? '.' : ',');
    var number = grouped + (brl ? ',' : '.') + (cents.length < 2 ? '0' : '') + cents;

    return code === 'BRL' ? 'R$ ' + number : code === 'USD' ? 'US$ ' + number : code + ' ' + number;
  }

  function isPrice(price) {
    return price !== null &&
      typeof price === 'object' &&
      typeof price.amount === 'number' &&
      Number.isInteger(price.amount) &&
      price.amount >= 0 &&
      typeof price.currencyCode === 'string' &&
      /^[A-Za-z]{3}$/.test(price.currencyCode);
  }

  function show(code, cycle, prices, per) {
    if (!Array.isArray(prices)) {
      return;
    }

    var valid = prices.filter(isPrice).sort(function (a, b) {
      var ca = a.currencyCode.toUpperCase();
      var cb = b.currencyCode.toUpperCase();

      return rank(ca) - rank(cb) || (ca < cb ? -1 : ca > cb ? 1 : 0);
    });

    if (valid.length === 0) {
      return;
    }

    var slots = document.querySelectorAll('[data-price="' + code + '.' + cycle + '"]');

    // The amounts and the period in spans of their own, so that a page can
    // set them apart, as the home page does.
    for (var i = 0; i < slots.length; i++) {
      var amount = document.createElement('span');
      var period = document.createElement('span');

      amount.className = 'amount';
      // Several currencies take a smaller size, so they fit a plan card.
      if (valid.length > 1) {
        amount.classList.add('multi');
      }
      amount.textContent = valid.map(formatPrice).join(' / ');
      period.className = 'per';
      period.textContent = 'per ' + per;
      slots[i].textContent = '';
      slots[i].appendChild(amount);
      slots[i].appendChild(document.createTextNode(' '));
      slots[i].appendChild(period);
    }

    // The currency note says nothing until a price shows.
    var notes = document.querySelectorAll('[data-price-note]');

    for (var j = 0; j < notes.length; j++) {
      notes[j].hidden = false;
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

        show(plan.code, 'monthly', plan.monthlyPrices, 'month');
        show(plan.code, 'yearly', plan.yearlyPrices, 'year');
      });
    })
    .catch(function () {
      // The page keeps its limits without prices.
    });
})();
