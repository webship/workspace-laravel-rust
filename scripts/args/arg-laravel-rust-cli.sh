#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Laravel Rust app in this workspace.')
parser.add_argument('-r', '--run',
                    default="_none_",
                    help='A command of the app to run in its container, without the leading ./app. Example: --run "route:list"')
parser.add_argument('-b', '--rebuild',
                    action='store_true',
                    default=False,
                    help='Build the front end, compile the app, migrate the database and start the app again.')
parser.add_argument('-p', '--production',
                    action='store_true',
                    default=False,
                    help='Run the app as a live app runs (APP_ENV=production, APP_DEBUG=false) and start it again.')
parser.add_argument('-D', '--debug',
                    action='store_true',
                    default=False,
                    help='Run the app in debug mode (APP_ENV=local, APP_DEBUG=true) and start it again.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Add the default accounts. An account that is already there gets its name, password and state back.')
parser.add_argument('-c', '--cancel-users',
                    action='store_true',
                    default=False,
                    help='Delete the default accounts.')
ARGEOF
