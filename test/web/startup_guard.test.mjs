import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../../web/index.html', import.meta.url), 'utf8');
const preferences = html.match(/<script id="web-startup-preferences">([\s\S]*?)<\/script>/)[1];
const guard = html.match(/<script id="web-startup-guard">([\s\S]*?)<\/script>/)[1];
const bootstrap = readFileSync(new URL('../../web/flutter_bootstrap.js', import.meta.url), 'utf8')
  .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');

function fixture(base = 'https://cabinet.synthetic.test/') {
  let time = 0, timerID = 0, reloads = 0, config;
  const timers = new Map(), listeners = new Map();
  const ids = ['flutter-splash', 'flutter-startup-spinner', 'flutter-startup-status', 'flutter-startup-slow', 'flutter-startup-error', 'flutter-startup-retry'];
  const nodes = Object.fromEntries(ids.map(id => [id, {
    hidden: html.match(new RegExp(`<[^>]+id="${id}"[^>]*>`))[0].includes(' hidden'), removed: false, classes: [],
    classList: { add(value) { nodes[id].classes.push(value); } },
    remove() { this.removed = true; }, addEventListener(type, fn) { this[type] = fn; },
  }]));
  const window = {
    location: { origin: 'https://cabinet.synthetic.test', reload() { reloads++; } },
    setTimeout(fn, delay) { timers.set(++timerID, { at: time + delay, fn }); return timerID; },
    clearTimeout(id) { timers.delete(id); },
    addEventListener(type, fn) { if (!listeners.has(type)) listeners.set(type, new Set()); listeners.get(type).add(fn); },
    removeEventListener(type, fn) { listeners.get(type)?.delete(fn); },
  };
  const document = { baseURI: base, getElementById: id => nodes[id] };
  const context = vm.createContext({ window, document, URL, _flutter: { loader: { load(value) { config = value; } } } });
  vm.runInContext(guard, context);
  return { window, nodes, context, get config() { return config; }, get reloads() { return reloads; },
    boot(load) { if (load) context._flutter.loader.load = load; vm.runInContext(bootstrap, context); },
    event(type, event = {}) { for (const fn of [...(listeners.get(type) ?? [])]) fn(event); },
    tick(ms) { time += ms; for (const [id, timer] of [...timers]) if (timer.at <= time) { timers.delete(id); timer.fn(); } },
  };
}

test('the loading scene can start from a subdirectory before Flutter loads', () => {
  const splash = html.split('<div id="flutter-splash">')[1].split('<script')[0];
  const sources = [...splash.matchAll(/(?:srcset|src)="([^"]+)"/g)].map(match => match[1]);
  assert.equal(sources.length, 3);
  const base = new URL('https://cabinet.synthetic.test/sub/');
  for (const source of sources) {
    assert.ok(new URL(source, base).href.startsWith(base.href));
    const frame = readFileSync(new URL('../../web/' + source, import.meta.url));
    assert.equal(frame.toString('ascii', 8, 12), 'WEBP');
  }
  assert.match(splash, /Загрузка кабинета…/);
  assert.match(splash, /正在加载个人中心…/);
  assert.doesNotMatch(splash, /2[AА]/i);
});

test('splash uses the saved language and theme before Flutter starts', () => {
  const root = { lang: 'ru', dataset: {} };
  const saved = { 'flutter.app_language': 'zh', 'flutter.app_theme_mode': 'light' };
  const context = {
    document: { documentElement: root },
    localStorage: { getItem: key => JSON.stringify(saved[key]) },
    navigator: { language: 'ru-RU' },
    matchMedia: () => ({ matches: true }),
  };
  vm.runInNewContext(preferences, context);
  assert.deepEqual(root, { lang: 'zh', dataset: {} });
  saved['flutter.app_theme_mode'] = 'dark';
  context.matchMedia = () => ({ matches: false });
  vm.runInNewContext(preferences, context);
  assert.equal(root.dataset.startupTheme, 'dark');
});

test('splash follows browser settings when local preferences are unavailable', () => {
  const root = { lang: 'ru', dataset: {} };
  vm.runInNewContext(preferences, {
    document: { documentElement: root },
    localStorage: { getItem() { throw new Error('Storage disabled'); } },
    navigator: { language: 'zh-CN' },
    matchMedia: () => ({ matches: true }),
  });
  assert.deepEqual(root, { lang: 'zh', dataset: { startupTheme: 'dark' } });
});

test('only a Chinese startup preloads the local CJK fallback before Flutter', () => {
  for (const lang of ['ru', 'zh']) {
    const base = 'https://cabinet.synthetic.test/customer/';
    const f = fixture(base);
    const links = [];
    Object.assign(f.context.document, {
      documentElement: { lang },
      createElement: tag => ({ tag }),
      head: { appendChild: link => links.push(link) },
    });
    f.boot();
    assert.ok(f.config);
    assert.equal(links.length, lang === 'zh' ? 1 : 0);
    if (lang === 'zh') {
      const [font] = links;
      assert.equal(font.tag, 'link');
      assert.equal(font.rel, 'preload');
      assert.equal(font.as, 'fetch');
      assert.equal(font.crossOrigin, 'anonymous');
      assert.equal(new URL(font.href, base).href, base + 'vendor/noto-sans-sc/v40/regular.woff2');
    }
  }
});

test('web CJK fallback is the licensed full font and stays out of mobile assets', () => {
  const path = 'vendor/noto-sans-sc/v40/regular.woff2';
  const font = new URL('../../web/' + path, import.meta.url);
  const bytes = readFileSync(font);
  assert.equal(bytes.toString('ascii', 0, 4), 'wOF2');
  assert.equal(bytes.readUInt32BE(8), bytes.length);
  assert.equal(createHash('sha256').update(bytes).digest('hex'),
    '5dcdb3cf4e1ff290947596efd6e344cf5a9b330781e72f1252e5329f9664bd2b');
  assert.match(readFileSync(new URL('OFL.txt', font), 'utf8'), /SIL OPEN FONT LICENSE Version 1\.1/);
  const loader = readFileSync(new URL('../../lib/src/app/theme/web_cjk_font.dart', import.meta.url), 'utf8');
  assert.ok(loader.includes(path), 'Flutter must reuse the preload URL');
  assert.doesNotMatch(readFileSync(new URL('../../pubspec.yaml', import.meta.url), 'utf8'),
    /^\s*-\s+(?:asset:\s+)?web\//m);
});

test('same-origin CanvasKit respects a local base path and rejects cross-origin base', () => {
  for (const [base, expected] of [['https://cabinet.synthetic.test/sub/', 'https://cabinet.synthetic.test/sub/canvaskit/'],
    ['https://foreign.synthetic.test/sub/', 'https://cabinet.synthetic.test/canvaskit/']]) {
    const f = fixture(base); f.boot(); assert.equal(f.config.config.canvasKitBaseUrl, expected);
  }
});

test('pending downloads keep loading past 45 seconds and offer a manual retry', () => {
  const f = fixture(); f.boot();
  f.tick(14999);
  assert.equal(f.nodes['flutter-startup-slow'].hidden, true);
  assert.equal(f.nodes['flutter-startup-retry'].hidden, true);
  assert.equal(f.nodes['flutter-startup-status'].hidden, false);
  f.tick(1);
  assert.equal(f.nodes['flutter-startup-status'].hidden, true);
  assert.equal(f.nodes['flutter-startup-slow'].hidden, false);
  assert.equal(f.nodes['flutter-startup-retry'].hidden, false);
  f.tick(75000);
  assert.equal(f.nodes['flutter-startup-error'].hidden, true);
  assert.equal(f.nodes['flutter-startup-spinner'].hidden, false);
  assert.equal(f.reloads, 0);
  f.nodes['flutter-startup-retry'].click(); assert.equal(f.reloads, 1);
  assert.match(html, /加载时间比平时更长/);
});

test('engine and runApp rejections display retry without exposing error contents', async () => {
  for (const stage of ['engine', 'runApp']) {
    const f = fixture(); f.boot();
    const error = new Error('synthetic-private-diagnostic');
    await assert.rejects(f.config.onEntrypointLoaded({ initializeEngine: async () => {
      if (stage === 'engine') throw error;
      return { runApp: async () => { throw error; } };
    } }));
    assert.equal(f.nodes['flutter-startup-error'].hidden, false);
    assert.ok(!html.includes(error.message)); assert.equal(f.reloads, 0);
  }
});

test('loader and required script errors show retry and clear the loading status', async () => {
  for (const mode of ['sync', 'promise', 'script', 'execution']) {
    const f = fixture();
    if (mode === 'sync') f.boot(() => { throw new Error('synthetic'); });
    if (mode === 'promise') { f.boot(() => Promise.reject(new Error('synthetic'))); await Promise.resolve(); }
    if (mode === 'script') f.event('error', { target: { src: 'flutter_bootstrap.js' } });
    if (mode === 'execution') f.event('error', { filename: 'https://cabinet.synthetic.test/main.dart.js?v=86' });
    f.tick(15000);
    assert.equal(f.nodes['flutter-startup-error'].hidden, false, mode);
    assert.equal(f.nodes['flutter-startup-spinner'].hidden, true, mode);
    assert.equal(f.nodes['flutter-startup-slow'].hidden, true, mode);
    assert.equal(f.nodes['flutter-startup-retry'].hidden, false, mode);
    assert.equal(f.reloads, 0);
  }
});

test('unrelated resource failures leave startup running', () => {
  const f = fixture();
  f.event('error', { target: { src: 'https://example.invalid/optional.js' } });
  f.event('unhandledrejection');
  assert.equal(f.nodes['flutter-startup-error'].hidden, true);
  assert.equal(f.nodes['flutter-startup-spinner'].hidden, false);
});

test('a late first frame removes the loading status and later errors cannot cover app', () => {
  const f = fixture(); f.tick(59000); assert.equal(f.nodes['flutter-startup-slow'].hidden, false);
  f.event('flutter-first-frame'); assert.deepEqual(f.nodes['flutter-splash'].classes, ['hidden']);
  f.tick(380); assert.equal(f.nodes['flutter-splash'].removed, true);
  f.window.twoaWebStartup.fail(); f.event('error'); f.tick(90000);
  assert.equal(f.reloads, 0); assert.deepEqual(f.nodes['flutter-splash'].classes, ['hidden']);
});

test('successful first frame clears the status timer', async () => {
  const f = fixture(); f.boot();
  await f.config.onEntrypointLoaded({ initializeEngine: async () => ({ runApp: async () => f.event('flutter-first-frame') }) });
  f.tick(45000); assert.equal(f.nodes['flutter-startup-error'].hidden, true);
  assert.equal(f.nodes['flutter-startup-slow'].hidden, true);
  assert.equal(f.nodes['flutter-splash'].removed, true); assert.equal(f.reloads, 0);
});

test('Belarusian splash honors manual language and browser preference order', () => {
  for (const [saved, languages, expected] of [
    ['be', ['zh-CN'], 'be'],
    [null, ['en-US', 'be-BY', 'zh-CN'], 'en'],
    [null, ['fr', 'be-BY'], 'be'],
    ['en', ['zh-CN'], 'en'],
    ['ru', ['be-BY'], 'ru'],
    ['invalid', ['fr'], 'ru'],
  ]) {
    const root = { dataset: {} };
    vm.runInNewContext(preferences, {
      document: { documentElement: root },
      localStorage: { getItem: () => JSON.stringify(saved) },
      navigator: { languages },
      matchMedia: () => ({ matches: false }),
    });
    assert.equal(root.lang, expected);
  }
});
