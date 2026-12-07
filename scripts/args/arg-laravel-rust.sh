#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its name on the container runtime (its host name too).')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose) or podman.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Give the app its first account: the workspace account (needs the test app).')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='With --install, add the default accounts: the ones the test scenarios log in as.')
parser.add_argument('-n', '--no-test-app',
                    dest='TEST_APP',
                    action='store_const',
                    const='no',
                    default='yes',
                    help="Leave out the step pack's test app: the app stays as the installer makes it (a welcome page, no accounts pages).")
parser.add_argument('-p', '--production',
                    action='store_true',
                    default=False,
                    help='Run the app as a live app runs: APP_ENV=production and APP_DEBUG=false (error pages instead of the debug page).')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the app in a browser when it is ready.')
parser.add_argument('--cli-version',
                    default="",
                    help='The release of the installer to make the app with, instead of the one the plugin was proven on. Example: --cli-version 0.5.2')
parser.add_argument('--framework-version',
                    default="",
                    help='Pin the framework at this release in Cargo.lock, instead of the one the installer brings. Example: --framework-version 0.2.0')
ARGEOF
