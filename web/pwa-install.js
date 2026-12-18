(() => {
  'use strict';
  // iPadOS can report MacIntel in desktop mode. iOS doesn't expose a native
  // install prompt: show instructions only, never intercept browser prompts.
  window.miauCrocheShowInstallHelp = () => {
    const ios = /iPad|iPhone|iPod/i.test(navigator.userAgent || '') ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    const standalone = navigator.standalone === true ||
      window.matchMedia('(display-mode: standalone)').matches;
    return ios && !standalone;
  };
})();
