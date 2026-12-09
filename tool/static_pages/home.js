// The static home page's one script: it sends a tab that is signed in to the
// app back to the app.
//
// tool/build_static_pages.dart copies this file into the web build as
// /static-pages/home.js, and the home page loads it in its <head>, without
// defer, so it runs before the page is drawn. The page is served at /, which
// is also the address of the app's home screen: reloading that screen, or
// coming back to it from another site, loads this page instead of the app.
// The web build keeps its session in the tab's session storage under the
// entry below (SecureTokenStore.webSessionEntry; a test keeps the two in
// step). When the tab holds one, this replaces the page with /login, which
// the app answers by going home, or by asking to sign in again if the
// session has ended. A visitor without one stays on the page. The entry is
// only looked at: its value is encrypted, and this does not read it.
(function () {
  'use strict';

  try {
    if (window.sessionStorage.getItem('FlutterSecureStorage.heimdall.session.token') !== null) {
      window.location.replace('/login');
    }
  } catch (e) {
    // Storage refused (a privacy setting): the page stays.
  }
})();
