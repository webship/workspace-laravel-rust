#!/usr/bin/env bash

# Installed by the laravel-rust plugin (plugins.sh --install laravel-rust); __WORKSPACE__ is the workspace it was installed into.
#
# The commands of one app of Laravel's Rust edition in this workspace, in its container: say what the
# app is, run one of its commands, compile it again, switch between production and debug mode, add or
# remove the default accounts. (The Rust edition has no maintenance mode yet.) Nothing here runs on
# the host.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="laravel-rust";

ARGPARSE_DESCRIPTION="Run the commands of a Laravel Rust app of __WORKSPACE__: status, a command, a rebuild, production or debug mode, the default accounts"
# The args file comes with the plugin: core/scripts/plugins/laravel-rust/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/laravel-rust/args/arg-laravel-rust-cli.sh || exit 1 ;

shift $#;

laravel_rust_cli_tool ;
