import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const project = fileURLToPath(new URL('../../', import.meta.url));
const source = readFileSync(join(project, 'web/flutter_bootstrap.js'), 'utf8')
  .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');
const wasm = Buffer.from([0, 97, 115, 109, 1, 0, 0, 0]);

function fixture(t, { omit = '' } = {}) {
  const dir = mkdtempSync(join(tmpdir(), '2a-renderer-'));
  t.after(() => rmSync(dir, { recursive: true }));
  const bootstrap = join(dir, 'flutter_bootstrap.js');
  writeFileSync(bootstrap, source);
  for (const variant of ['', 'chromium/', 'webparagraph/']) {
    mkdirSync(join(dir, 'canvaskit', variant), { recursive: true });
    for (const ext of ['js', 'wasm']) {
      const path = variant + 'canvaskit.' + ext;
      if (path !== omit) writeFileSync(join(dir, 'canvaskit', path), ext === 'js' ? '// SDK' : wasm);
    }
  }
  function prepare() {
    execFileSync('dart', ['tools/prepare_web_engine.dart', dir], { cwd: project, stdio: 'pipe' });
    return readFileSync(bootstrap, 'utf8');
  }
  return { dir, prepare, bootstrap };
}

function renderer(script, baseURI) {
  let url;
  const origin = 'https://app.example.test';
  vm.runInNewContext(script, {
    window: { location: { origin } }, document: { baseURI }, URL,
    _flutter: { loader: { load({ config }) { url = config.canvasKitBaseUrl; } } },
  });
  return url;
}

test('renderer pairs share an immutable version, including late requests', (t) => {
  const { dir, prepare } = fixture(t);
  const base = 'https://app.example.test/sub/';
  const first = prepare();
  const version = renderer(first, base).slice(base.length);
  assert.match(version, /^canvaskit\/v-[0-9a-f]{64}\/$/);
  assert.equal(renderer(first, 'https://untrusted.example.test/'), 'https://app.example.test/' + version);
  assert.equal(prepare(), first);
  for (const variant of ['', 'chromium/', 'webparagraph/']) {
    for (const ext of ['js', 'wasm']) {
      const filename = variant + 'canvaskit.' + ext;
      assert.deepEqual(readFileSync(join(dir, version, filename)), readFileSync(join(dir, 'canvaskit', filename)));
    }
  }

  // Changing either file changes both URLs. Never overwrite a previous revision.
  const js = 'chromium/canvaskit.js';
  writeFileSync(join(dir, 'canvaskit', js), '// new SDK');
  const second = prepare();
  assert.notEqual(second, first);
  assert.equal(readFileSync(join(dir, version, js), 'utf8'), '// SDK');
  writeFileSync(join(dir, 'canvaskit/canvaskit.wasm'), Buffer.concat([wasm, Buffer.from([0, 1, 0])]));
  assert.notEqual(prepare(), second);
});

test('packaging rejects missing or invalid WASM before switching the bootstrap', (t) => {
  const missing = 'chromium/canvaskit.wasm';
  const { dir, prepare, bootstrap } = fixture(t, { omit: missing });
  assert.throws(prepare, /Incomplete renderer pair/);
  writeFileSync(join(dir, 'canvaskit', missing), '<!doctype html>');
  assert.throws(prepare, /Invalid WebAssembly/);
  assert.equal(readFileSync(bootstrap, 'utf8'), source);
});

test('deployment prepares the renderer and rejects missing binaries instead of serving HTML', () => {
  for (const file of ['Dockerfile', 'build_web.sh', '.github/workflows/deploy-web.yml']) {
    const script = readFileSync(join(project, file), 'utf8');
    const build = script.indexOf('flutter build web --release');
    const prepare = script.indexOf('dart tools/prepare_web_engine.dart build/web');
    assert.ok(build >= 0 && prepare > build, file);
    if (file === 'Dockerfile') assert.ok(prepare < script.indexOf('COPY --from=builder'));
  }
  const nginx = readFileSync(join(project, 'deploy/nginx.conf'), 'utf8');
  for (const path of ['^~ /canvaskit/v-', '^~ /canvaskit/', '~* \\.wasm$']) {
    const rule = nginx.split('location ' + path + ' {')[1]?.split('}')[0];
    assert.ok(rule?.includes('try_files $uri =404;'), path);
    assert.equal(rule.includes('immutable'), path === '^~ /canvaskit/v-');
  }
});
