{{flutter_js}}
{{flutter_build_config}}

(function() {
  function fail() {
    if (window.twoaWebStartup) window.twoaWebStartup.fail();
  }
  try {
    // The packaging step pins every renderer asset to one content revision.
    // Local flutter run serves the original SDK directory.
    const rendererPath = 'canvaskit/';
    var canvasKitBase = new URL(rendererPath, document.baseURI);
    if (canvasKitBase.origin !== window.location.origin) {
      canvasKitBase = new URL('/' + rendererPath, window.location.origin);
    }
    // Match the language selected by index.html, including a saved preference.
    // FontLoader consumes this same-origin request after the first frame.
    if (document.documentElement?.lang === 'zh') {
      const link = document.createElement('link');
      link.rel = 'preload';
      link.as = 'fetch';
      link.crossOrigin = 'anonymous';
      link.href = 'vendor/noto-sans-sc/v40/regular.woff2';
      document.head.appendChild(link);
    }
    var loading = _flutter.loader.load({
      config: { canvasKitBaseUrl: canvasKitBase.href },
      onEntrypointLoaded: async function(engineInitializer) {
        try {
          const appRunner = await engineInitializer.initializeEngine();
          await appRunner.runApp();
        } catch (error) {
          fail();
          throw error;
        }
      },
    });
    if (loading && typeof loading.catch === 'function') loading.catch(fail);
  } catch (_) {
    fail();
  }
})();
