const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const web = resolve(__dirname, '../web');
const read = name => readFileSync(resolve(web, name));

test('manifest and Apple icon work from a subdirectory', () => {
  const base = new URL('https://example.test/miau-croche/manifest.json');
  const manifest = JSON.parse(read('manifest.json'));
  for (const path of [manifest.id, manifest.scope, manifest.start_url]) {
    assert.equal(new URL(path, base).pathname, '/miau-croche/');
  }
  assert.equal(manifest.display, 'standalone');
  assert.equal(manifest.lang, 'pt-BR');
  assert.ok(manifest.icons.some(icon => icon.purpose === 'maskable'));
  for (const icon of [...manifest.icons, {src: 'icons/apple-touch-icon.png', sizes: '180x180'}]) {
    const png = read(icon.src);
    assert.equal(png.toString('hex', 0, 8), '89504e470d0a1a0a');
    assert.equal(`${png.readUInt32BE(16)}x${png.readUInt32BE(20)}`, icon.sizes);
  }
  assert.match(read('index.html').toString(), /apple-touch-icon.*icons\/apple-touch-icon.png/);
});

test('help is optional and hidden when installed, on desktop and non-Apple devices', () => {
  function shown(navigator, standalone = false) {
    const window = { matchMedia: () => ({ matches: standalone }) };
    vm.runInNewContext(read('pwa-install.js').toString(), { window, navigator });
    return window.miauCrocheShowInstallHelp();
  }
  assert.equal(shown({ userAgent: 'iPhone Safari' }), true);
  assert.equal(shown({ userAgent: 'iPad Safari' }), true);
  assert.equal(shown({ platform: 'MacIntel', maxTouchPoints: 5 }), true);
  assert.equal(shown({ userAgent: 'iPhone Safari', standalone: true }), false);
  assert.equal(shown({ userAgent: 'iPhone Safari' }, true), false);
  assert.equal(shown({ platform: 'MacIntel', maxTouchPoints: 0 }), false);
  assert.equal(shown({ userAgent: 'Android Chrome' }), false);
});
