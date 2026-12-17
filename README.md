# @webship.co/workspace-laravel-rust

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-laravel-rust) · [GitHub](https://github.com/webship/workspace-laravel-rust) · [Issues](https://github.com/webship/workspace-laravel-rust/issues) · [Releases](https://github.com/webship/workspace-laravel-rust/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Laravel's Rust edition for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a
builder that makes a real app in containers with the official installer (`laravel new --rust`) and puts
the [Rust step pack](https://github.com/webship/laravel-rust-steps)'s test app on it, a CLI tool for the
apps it built, the default accounts, the step pack wired into the workspace's testing setup, and its
AI items — two agents, a skill, a command and two prompts — each listed in the workspace folder of
its kind.

**The Rust edition is a beta** (0.x, first released 2026-12-02): releases before 1.0 may change its APIs
and pages. The builder is pinned to the installer and the Rust toolchain it was proven on (CLI 0.5.1,
Rust 1.100.1) and moves with the beta.

The installer's app has a welcome page, a health route, a version route and the framework's error
pages, and no accounts pages: the beta ships no starter kit yet. The builder therefore puts the step
pack's test app on it (`test-app/` of `@webship-js/laravel-rust-steps`): log in, register, forgot and
reset password, email verification, password confirmation, a dashboard and the settings, written from
the framework's own guides and shaped like the PHP edition's official starter kits. `--no-test-app`
leaves the app as the installer makes it. When official starter kits for the Rust edition come, the
builder will offer them.

The workspace is container-based (DDEV by default): a project of the Rust edition is a row like any
other, so the row menus the core draws (start, stop, launch, backup, clone, remove, tests) work on it
unchanged.

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`, and from the Laravel
plugin, `@webship.co/workspace-laravel`.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-laravel-rust --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate laravel-rust --with-needs                         # plugins.laravel-rust in settings.yml
bash core/scripts/plugins.sh --install laravel-rust                                       # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure laravel-rust                                     # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require laravel-rust --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is
idempotent. `--uninstall` removes what it placed; an AI item you edited stays.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active
workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-laravel-rust-project.sh`, `cmd-tools-laravel-rust-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `laravel-rust-site-builder`, `laravel-rust-tester` | `ai-agents/` |
| The skill `laravel-rust-scenarios` | `ai-skills/` |
| The command `/laravel-rust-test` | `ai-commands/` |
| The prompts `laravel-rust-build-and-test`, `laravel-rust-scenarios-for-an-account` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh` and the Users tools this plugin's hooks answer to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate laravel-rust --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install laravel-rust
```

Everything the builder runs for an app runs in the app's own containers, through the container tool
the workspace already needs: Rust (with a C linker) and the installer's CLI are added to the project's web image, the app
is compiled and run there, PostgreSQL is the project's database container. The plugin asks for no
command of its own on the machine.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-laravel-rust-project.sh` | The builder, in the Build list as **Laravel Rust (beta)**, installed into every sites folder |
| `commands/cmd-tools-laravel-rust-cli.sh` | The app's commands for one app: what the app is, a command, a rebuild, production or debug mode, the default accounts |
| `scripts/functions/fun-laravel-rust.sh` | The bash functions behind both, sourced by bootstrap once installed; the names the core's tools look for (`set_laravel_rust_users`, `add_laravel_rust_users`, `cancel_laravel_rust_users`, `testing_configure_laravel_rust`) |
| `scripts/args/arg-laravel-rust.sh`, `arg-laravel-rust-cli.sh` | Their argparse; the Build form draws the builder's flags from the first |
| `testing/site.feature` | The first feature a project of the Rust edition gets when testing is set up |
| `ai/agents/laravel-rust-site-builder.md` | The agent that builds and maintains apps of the Rust edition with these commands |
| `ai/agents/laravel-rust-tester.md` | The agent that writes and runs scenarios with the Rust step pack |
| `ai/skills/laravel-rust-scenarios/` | The skill: the step pack's phrases by area, the traps found on a real app, three example features |
| `ai/commands/laravel-rust-test.md` | The slash command `/laravel-rust-test <app>`: set up, match every step, run, report |
| `ai/prompts/laravel-rust-build-and-test.md`, `laravel-rust-scenarios-for-an-account.md` | Two prompts: whole launch commands for a new session |
| `src/index.ts` | `register(api)`: what the assistant is told about the Rust edition here |
| `features/laravel-rust.feature` | Scenarios for the dashboard's own browser suite |
| `features/laravel-rust-runtimes.feature` | The row and the pages of an app built on Docker Compose |

The `workspacePlugin` block in `package.json` is the manifest the installer reads.

## Users and roles

The accounts the plugin makes on a site, the ones a scenario signs in as, each with a real role of Laravel (Rust) (the build makes them with its own tools).

| User | Role in Laravel (Rust) | What they can do |
| --- | --- | --- |
| `member` | verified email | Dashboard, settings |
| `unverified` | unverified email | Kept on the verification notice |

Roles as Laravel (Rust) documents them: https://laravel.com/docs/starter-kits

## The commands

Run them from a sites folder. `--help` is safe on both.

### Build an app

```bash
cd ~/workspace/dev
bash cmd-laravel-rust-project.sh myapp --install --add-users
```

| Flag | What it does |
| --- | --- |
| `--install` | The workspace account as the first account of the app (needs the test app) |
| `--add-users` | With `--install`: add the default accounts |
| `--no-test-app` | The app as the installer makes it: no accounts pages, no accounts |
| `--production` | Run the app as a live app runs: `APP_ENV=production`, `APP_DEBUG=false` (error pages instead of the debug page) |
| `--cli-version <x>` | Another release of the installer than the one the plugin was proven on |
| `--framework-version <x>` | Pin the framework in `Cargo.lock`, for example `0.2.0` |
| `--runtime <name>` | The container runtime to build on: `ddev` (the default), `docker` or `podman`. See [Runtimes](#runtimes) |
| `--launch` | Open the app when it is ready |

The app answers at `https://myapp.ddev.site`, the login at `/login`, its mail catcher at
`https://myapp.ddev.site:8026`. The build:

1. runs `ddev config --project-type=generic --webserver-type=generic --database=postgres:17` with the
   Node.js of the workspace (24), and writes `.ddev/config.laravel-rust.yaml` (the router sends the
   project's address to the app's port 8000, the app runs as a daemon of the web container, the crates
   and the build stay in the project's `.cargo-home/`), a web image with Rust (and a C linker) and the
   installer's CLI, and caps (web 2.5 GB, database 512 MB);
2. makes the app with the installer in the web container (`laravel new --rust`) and, unless
   `--no-test-app`, puts the step pack's test app on it (`test-app/apply.sh` of the pack, from npm);
3. points the app at the project's own PostgreSQL (`db`/`db`/`db` on the host `db`) and mail catcher,
   with mail sent as the request runs (`QUEUE_CONNECTION=sync`);
4. compiles it (two jobs at a time, no debug info, so it fits the web container's 2.5 GB), builds the
   front end, migrates the database and starts the app;
5. with `--install`, writes the workspace account through the app's seeder.

A project of the same name is deleted first. The first build of a project downloads Rust and the
installer into its web image and the crates into `.cargo-home/`, and compiles them: about 2 GB in the
project and a few minutes of two busy cores. A later build of the same project is quicker. Start one
only with at least 4.5 GB of memory available.

`WEBSHIP_LARAVEL_RUST_TEST_APP=<folder>` takes the test app from a checkout of the pack's `test-app/`
instead of npm.

### Runtimes

```bash
bash cmd-laravel-rust-project.sh myapp --install --add-users                        # DDEV, the default
bash cmd-laravel-rust-project.sh myapp --install --add-users --runtime docker       # Docker Compose
bash cmd-laravel-rust-project.sh myapp --install --add-users --runtime podman       # Podman
```

On DDEV the builder writes DDEV's own files (a generic project, Rust and the installer in the web image,
the app as a daemon of the web container). On Docker Compose and Podman it goes through the
workspace's runtime layer: the project is claimed for this plugin (`platform: laravel-rust`), its web
image is Rust's own (`rust:1.100.1-bookworm`) at the pinned version with Node.js and the installer's CLI on top, the layer runs
the app's server, PostgreSQL and the mail catcher are services of the project's stack, and each
container is capped (web 2.5 GB, database 512 MB). The app answers at the address the build prints.
Proven: DDEV on a workstation, Docker Compose in this plugin's CI (the app as the installer makes it,
`features/laravel-rust-runtimes.feature`). Kubernetes is not offered: the app is compiled in its web
container, which a pod of the layer is not made for.

### Work on an app

```bash
bash cmd-tools-laravel-rust-cli.sh myapp                                    # version, mode, accounts
bash cmd-tools-laravel-rust-cli.sh myapp --run "migrate:status"
bash cmd-tools-laravel-rust-cli.sh myapp --rebuild                          # front end, compile, migrate, restart
bash cmd-tools-laravel-rust-cli.sh myapp --debug                            # debug mode; --production to go back
bash cmd-tools-laravel-rust-cli.sh myapp --add-users                        # the default accounts
bash cmd-tools-laravel-rust-cli.sh myapp --cancel-users                     # delete them
```

### The default accounts

| Account | Address | State | Handle in the tests |
| --- | --- | --- | --- |
| `member` | `member@example.com` | address verified | `member` |
| `unverified` | `unverified@example.com` | address not verified | `unverified` |

The test app has no roles: what tells two accounts apart is whether the address is verified, and the
app keeps an unverified account on its verification notice. Each account has the password of the
workspace's other default lists. They are for local apps and for tests; the app's first account is
the workspace account and is never written into a test. The row's Users menu (**Add the test users**)
and `bash cmd-tools-add-users.sh myapp laravel_rust` add the same list through the app's seeder; adding
them again gives them back their name, password and state.

### Test an app

```bash
bash cmd-tools-testing.sh myapp                 # webship-js, the step pack, the users registry, a first feature
bash cmd-tools-testing.sh myapp --run           # run the suite in the container
bash cmd-tools-testing.sh myapp --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a project of the Rust edition it also adds
`@webship-js/laravel-rust-steps` to `package.json` (it brings `@webship-js/laravel-steps` and loads its
steps), lists its step definitions in `cucumber.js` after webship-js's own, writes the users registry
(the handles above, overridable with `LARAVEL_RUST_<HANDLE>_EMAIL` and `LARAVEL_RUST_<HANDLE>_PASSWORD`),
the mailbox of the project (`mailUrl`) and the tags that keep the pack's lanes (`@debug-page`; the
Rust edition has no maintenance mode yet) out of a normal run, places `tests/features/site.feature` when
the project has none, and makes sure the default accounts are on the app. The app's `package.json`
says `"type": "module"`: the setup turns `cucumber.js` into an ES module that exports the same profile,
and gives `tests/` a `package.json` of its own that keeps the step definitions there CommonJS. Run it
again and it adds what is missing and keeps what you changed.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and
`--install` places it in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `laravel-rust-site-builder` | Build, update, maintain or remove an app of the Rust edition with the commands above, in containers only |
| Agent | `laravel-rust-tester` | Set the testing stack up, look at the app in the Playwright MCP browser first, write scenarios from the pack's steps and run them; it never creates an account in a suite and never writes a platform name into a step phrase |
| Skill | `laravel-rust-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the handles of the users registry, the traps found on a real app, and three features that pass on a fresh app |
| Command | `/laravel-rust-test <app> [feature or @tag]` | Run the suite of an app from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `laravel-rust-build-and-test` | Start a session that builds an app, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `laravel-rust-scenarios-for-an-account` | Start a session that writes and runs the scenarios of one account |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill
or a command into Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or
from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh laravel-rust-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh laravel-rust-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh laravel-rust-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the
dashboard's **New screen** form lists it as a template. By hand, fill the placeholders in and run
the command of the file from the folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and
the file layout are Claude Code's, the body of each item is plain Markdown that names no tool or
feature of one CLI, a command says in words what its arguments are, and the text between the
triple quotes of a prompt can be given to another AI CLI as it is.

Every step phrase the items show is checked against the definitions of the step packs and of
webship-js (`tests/fixtures/step-definitions.txt`), and every command and flag against the
plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's
`features/laravel-rust.feature` against a dashboard with this plugin installed
(`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.
