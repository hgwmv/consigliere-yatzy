const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.join(__dirname, '..');

test('all browser JavaScript parses', () => {
  for (const file of ['engine.js', 'stats.js', 'supabase-client.js']) {
    assert.doesNotThrow(() => new vm.Script(fs.readFileSync(path.join(root, file), 'utf8'), { filename: file }), file);
  }
  const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
  const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/gi)];
  assert.equal(scripts.length, 1, 'expected one application script block');
  assert.doesNotThrow(() => new vm.Script(scripts[0][1], { filename: 'index.html inline application' }));
});

test('the Supabase browser config contains only the public key field', () => {
  const config = fs.readFileSync(path.join(root, 'supabase-config.js'), 'utf8');
  assert.match(config, /url:\s*"https:\/\/dpfiplgynctdxvugyysq\.supabase\.co"/);
  assert.match(config, /anonKey:\s*"sb_publishable_/);
  assert.doesNotMatch(config, /(?:service[_-]?role|secret[_-]?key)\s*[:=]/i);
});

test('legacy public ntfy transport has been removed', () => {
  const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
  assert.doesNotMatch(html, /ntfy\.sh|EventSource\(/i);
});
