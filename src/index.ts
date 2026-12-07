/**
 * Laravel's Rust edition (beta) for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the app's
 * CLI tool in the sites folders, their functions and argparse under core/scripts/plugins/laravel-rust/,
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill
 * in AI Skills, the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn
 * for it: the builder is in the Build list because it is a cmd-*-project.sh, the row menus are the
 * core's, the AI items are listed like any other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the
 * dashboard's own files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, and the name of the file that marks one of its projects (.ddev/config.laravel-rust.yaml). */
export const PLATFORM = 'laravel-rust';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-laravel-rust-project.sh', 'cmd-tools-laravel-rust-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['laravel-rust-site-builder', 'laravel-rust-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['laravel-rust-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['laravel-rust-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['laravel-rust-build-and-test', 'laravel-rust-scenarios-for-an-account'];

/** What the assistant is told about the Rust edition in this workspace. */
export function assistantContext(): string {
  return [
    "Laravel Rust (a plugin, @webship.co/workspace-laravel-rust; the framework's Rust edition is a beta): an app is built with",
    '`bash cmd-laravel-rust-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos),',
    "with the official installer (`laravel new --rust`) and the Rust step pack's test app on it (the accounts pages the beta does not ship;",
    '`--no-test-app` leaves the app as the installer makes it), in containers like every other project: on DDEV, at https://<name>.ddev.site,',
    'with Rust and the installer in the web image, PostgreSQL and the mail catcher of the project; `--production` runs it as a live app runs.',
    '`bash cmd-tools-laravel-rust-cli.sh <name>` says what the app is; `--run "<command>"` runs one of the app\'s commands in it,',
    '`--rebuild` compiles it again, `--production` and `--debug` switch its mode (the Rust edition has no maintenance mode yet),',
    '`--add-users` adds the default accounts (member, verified; unverified).',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Rust step pack; `--run` runs the suite.',
    `For this work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <app>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never run cargo, npm or the app on the host for a project; never write database settings into its .env by hand.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
