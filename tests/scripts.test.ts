import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-laravel-rust.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['ts-node/register'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/** A project folder with the testing stack scaffolded, marked as an app of the Rust edition or not, and the tooling folder the installer would have filled. */
function project(marked: boolean, type = 'module') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'laravel-rust-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), 'name: site1\ntype: generic\ndocroot: ""\n');
  if (marked) fs.writeFileSync(path.join(dir, '.ddev', 'config.laravel-rust.yaml'), 'web_extra_daemons: []\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', type, devDependencies: { 'webship-js': '^2.0.16' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  fs.mkdirSync(path.join(scripts, 'plugins', 'laravel-rust'), { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing', 'site.feature'), path.join(scripts, 'plugins', 'laravel-rust', 'site.feature'));
  return { root, dir, scripts };
}

/** Run bash with the plugin's functions sourced and `ddev` replaced by a recorder. */
function bash(script: string, env: Record<string, string> = {}) {
  return spawnSync('bash', ['-c', `ddev() { echo "ddev $*" >> "\${DDEV_LOG:-/dev/null}" ; return 0 ; }\nsource ${FUNCTIONS}\n${script}`],
    { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the default accounts are a verified one and one whose address is not verified, with example addresses', () => {
  const r = bash('set_laravel_rust_users ; for u in "${users[@]}" ; do n="user_${u}_name" ; m="user_${u}_mail" ; p="user_${u}_password" ; l="user_${u}_role" ; echo "${!n}|${!m}|${!p}|${!l}" ; done');
  assert.strictEqual(r.status, 0, r.stderr);
  const rows = r.stdout.trim().split('\n').map((l) => l.split('|'));
  assert.deepStrictEqual(rows.map((x) => x[0]), ['member', 'unverified']);
  assert.deepStrictEqual(rows.map((x) => x[3]), ['verified', 'unverified']);
  for (const [name, mail, password] of rows) {
    assert.strictEqual(mail, `${name}@example.com`);
    assert.ok(password.length >= 12 && /[a-z]/.test(password) && /[A-Z]/.test(password), 'it passes the password rules of the test app');
  }
});

test('the accounts are written by the app\'s own seeder, the password only in the environment of that one command, and removed in the database', () => {
  const p = project(true);
  const log = path.join(p.root, 'ddev.log');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log };
  let r = bash('set_laravel_rust_users ; add_laravel_rust_users', env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  let written = fs.readFileSync(log, 'utf8');
  assert.match(written, /^ddev exec WEBSHIP_ACCOUNT_PASSWORD=\S+ WEBSHIP_ACCOUNTS=.*\.\/target\/debug\/webship-app db:seed -n --force$/m);
  assert.match(written, /member\|member@example\.com\|verified/);
  assert.match(written, /unverified\|unverified@example\.com\|unverified/);
  assert.deepStrictEqual(fs.readdirSync(p.dir).filter((f) => !['.ddev', 'cucumber.js', 'package.json'].includes(f)), [], 'no file of the write is left in the project');
  fs.writeFileSync(log, '');
  r = bash('set_laravel_rust_users ; cancel_laravel_rust_users', env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  written = fs.readFileSync(log, 'utf8');
  assert.match(written, /psql -h db -U db -d db .*delete from users where email in \('member@example\.com','unverified@example\.com'\)/);
});

test('a project the builder did not make is not one: the tools refuse it and the testing hook leaves it alone', () => {
  const p = project(false);
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const r = bash('set_laravel_rust_users ; add_laravel_rust_users', env);
  assert.match(r.stdout, /is not an app of the Rust edition/);
  const before = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  const t = bash(`testing_configure_laravel_rust ${p.dir}`, env);
  assert.strictEqual(t.status, 0, t.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), before);
});

test('the testing hook wires the pack in once: package, step files, tags, mailbox, secret, users registry, an ES module cucumber.js and a first feature', () => {
  const p = project(true);
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const r = bash(`testing_configure_laravel_rust ${p.dir}`, env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/laravel-rust-steps'], '^2.0.0');
  const src = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(src, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/laravel-rust-steps\/tests\/step-definitions\/\*\.js',/);
  assert.doesNotMatch(src, /node_modules\/@webship-js\/laravel-steps\//, 'the pack loads the shared steps itself: listing them too would load a second copy');
  assert.match(src, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail and not @maintenance and not @debug-page'/);
  assert.match(src, /mailUrl: process\.env\.MAIL_URL \|\| \(process\.env\.LAUNCH_URL \|\| ''\)\.replace\(.*\+ ':8026'/);
  assert.match(src, /maintenanceSecret: process\.env\.MAINTENANCE_SECRET \|\| 'webship-maintenance-bypass'/);
  assert.match(src, /member: \{ email: process\.env\.LARAVEL_RUST_MEMBER_EMAIL \|\| 'member@example\.com', password: process\.env\.LARAVEL_RUST_MEMBER_PASSWORD \|\| '[^']+', name: 'member' \}/);
  assert.match(src, /unverified: \{ email: process\.env\.LARAVEL_RUST_UNVERIFIED_EMAIL/);
  assert.match(src, /^export default config\.default;$/m, 'the app is an ES module package, so cucumber.js is one too');
  assert.deepStrictEqual(JSON.parse(fs.readFileSync(path.join(p.dir, 'tests', 'package.json'), 'utf8')), { type: 'commonjs' });
  assert.ok(fs.existsSync(path.join(p.dir, 'tests', 'features', 'site.feature')));
  // Again: nothing more is added.
  const again = bash(`testing_configure_laravel_rust ${p.dir}`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), src);
});

test('the container tool is told what the app needs: Rust and the CLI pinned in the web image, the daemon behind the router, the caches in the project, and caps', () => {
  const p = project(true);
  const r = bash(`laravel_rust_write_ddev_config ${p.dir} 0.5.1`);
  assert.strictEqual(r.status, 0, r.stderr);
  const config = fs.readFileSync(path.join(p.dir, '.ddev', 'config.laravel-rust.yaml'), 'utf8');
  assert.match(config, /container_port: 8000\n\s+http_port: 80\n\s+https_port: 443/);
  assert.match(config, /while \[ ! -f \/var\/www\/html\/\.ready \]; do sleep 2; done; cd \/var\/www\/html && TRUSTED_PROXIES=\* SERVER_HOST=0\.0\.0\.0 SERVER_PORT=8000 exec \.\/target\/debug\/webship-app serve/, 'the app trusts the router\'s X-Forwarded-* headers: it is served over HTTPS');
  assert.match(config, /- CARGO_BUILD_JOBS=2\n\s+- CARGO_INCREMENTAL=0\n\s+- CARGO_PROFILE_DEV_DEBUG=0/, 'the compiler fits a web container of 2.5 GB');
  assert.match(config, /CARGO_HOME=\/var\/www\/html\/\.cargo-home/);
  const compose = fs.readFileSync(path.join(p.dir, '.ddev', 'docker-compose.laravel-rust.yaml'), 'utf8');
  assert.match(compose, /web:\n\s+mem_limit: 2560m\n\s+db:\n\s+mem_limit: 512m/);
  const docker = fs.readFileSync(path.join(p.dir, '.ddev', 'web-build', 'Dockerfile.laravel-rust'), 'utf8');
  assert.match(docker, /--default-toolchain 1\.100\.1/);
  assert.match(docker, /build-essential/, 'a C linker, which the compile needs');
  assert.match(docker, /cli-releases\/releases\/download\/v0\.5\.1\/laravel-cli-x86_64-unknown-linux-musl\.tar\.xz/);
});

test('the .env of the app is set key by key, replacing a key or a commented one, adding the rest', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'laravel-rust-env-'));
  const file = path.join(dir, '.env');
  fs.writeFileSync(file, 'APP_ENV=local\n# MAIL_HOST=x\nDATABASE_URL=postgres://postgres@127.0.0.1/laravel\n');
  const r = bash(`laravel_rust_dotenv_set ${file} APP_ENV=production MAIL_HOST=127.0.0.1 DATABASE_URL=postgres://db:db@db/db 'MAIL_FROM_NAME=Two words'`);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(file, 'utf8'), 'APP_ENV=production\nMAIL_HOST=127.0.0.1\nDATABASE_URL=postgres://db:db@db/db\nMAIL_FROM_NAME="Two words"\n');
});

test('on another runtime the layer is told the same: the claim, Rust\'s image pinned, Node.js and the CLI on top, the server, and caps', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'laravel-rust-rt-'));
  const log = path.join(dir, 'rt.log');
  const stubs = ['rt_claim', 'rt_stack', 'rt_serve', 'rt_memory'].map((f) => `${f}() { echo "${f} $*" >> ${log} ; }`).join('\n')
    + `\nrt_web_build() { echo "rt_web_build $*" >> ${log} ; cat >> ${log} ; }\nruntime_of() { echo docker ; }`;
  const r = bash(`${stubs}\nlaravel_rust_write_runtime_config 0.5.1`);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const calls = fs.readFileSync(log, 'utf8');
  assert.match(calls, /^rt_claim laravel-rust$/m);
  assert.match(calls, /^rt_stack image rust:1\.100\.1-bookworm$/m);
  assert.match(calls, /^rt_web_build laravel-rust$/m);
  assert.match(calls, /node-v24\.23\.0-linux-x64\.tar\.xz/);
  assert.match(calls, /cli-releases\/releases\/download\/v0\.5\.1\//);
  assert.match(calls, /^rt_serve 8000 while \[ ! -f \/var\/www\/html\/\.ready \].*TRUSTED_PROXIES=\* SERVER_HOST=0\.0\.0\.0 SERVER_PORT=8000 exec \.\/target\/debug\/webship-app serve$/m);
  assert.match(calls, /^rt_memory web 2560m$/m);
  assert.match(calls, /^rt_memory db 512m$/m);
  // A core without the layer is told so, and nothing is written.
  const old = bash('runtime_of() { echo docker ; }\nlaravel_rust_write_runtime_config 0.5.1');
  assert.notStrictEqual(old.status, 0);
  assert.match(old.stdout, /needs a Webship Workspace whose runtimes take an application's own stack/);
});

test('every part of a command in the container runs with the Cargo settings: they are exported, not a prefix of the first part', () => {
  const r = bash(`ddev() { echo "$*" ; }\nlaravel_rust_exec 'npm run build > /dev/null && cargo build'`);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(r.stdout, /^exec export CARGO_HOME=\/var\/www\/html\/\.cargo-home CARGO_BUILD_JOBS=2 CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0 ; npm run build > \/dev\/null && cargo build$/m);
});
