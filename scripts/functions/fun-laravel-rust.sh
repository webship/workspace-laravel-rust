#!/usr/bin/env bash

# Laravel's Rust edition for the Webship Workspace: build an app with the official installer, put the
# step pack's test app on it, run the app's commands, add its default accounts, and wire its step
# pack into the testing setup.
#
# Placed by `plugins.sh --install laravel-rust` in core/scripts/plugins/laravel-rust/functions/, where
# bootstrap sources it after the core's own functions. Everything runs in the project's containers
# (DDEV by default), never on the host: the web image gets Rust (with a C linker) and the installer's CLI, the app is
# compiled and run there as a daemon of the web container, the router serves it at the project's
# address, PostgreSQL is the container tool's database and the mail goes to its mail catcher. The
# Rust compiler runs two jobs at a time, so a build fits a web container capped at 2.5 GB; the crates and the
# build stay in the project (.cargo-home/), a few GB on the first build.
#
# DDEV has no project type for the Rust edition, so a project is recognised by a file
# (.ddev/config.laravel-rust.yaml, written by the builder), and four names are the ones the core's
# tools look for. A platform's name becomes part of a bash function name, so the hyphen of
# `laravel-rust` is an underscore there:
#   set_laravel_rust_users          the default accounts               (cmd-tools-add-users.sh <project> laravel_rust)
#   add_laravel_rust_users          create them through the app        (the same tool, and --add-users of the builder)
#   cancel_laravel_rust_users       delete them                        (cmd-tools-cancel-users.sh <project> laravel_rust)
#   testing_configure_laravel_rust  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack a Rust edition app is tested with, and the release line it is required at. Its
# test-app/ is the overlay the builder puts on a new app.
readonly LARAVEL_RUST_STEPS_PACKAGE='@webship-js/laravel-rust-steps';
readonly LARAVEL_RUST_STEPS_VERSION='^2.0.0';

# What the web image gets, pinned: the Rust toolchain and the installer's CLI (both editions are beta;
# the builder moves with them). --cli-version and --framework-version choose others.
readonly LARAVEL_RUST_RUST_VERSION='1.100.1';
readonly LARAVEL_RUST_CLI_VERSION='0.5.1';
# The Node.js the front end is built with on a runtime that is not DDEV (DDEV's web image has its own).
readonly LARAVEL_RUST_NODE_VERSION='24.23.0';

# Where the app lives in the web container, and the port it listens on.
readonly LARAVEL_RUST_ROOT='/var/www/html';
readonly LARAVEL_RUST_PORT='8000';

# What every Cargo command of a build runs with, on every runtime: the crates and the build in the project
# (.cargo-home/), two jobs at a time and no debug info, so a compile fits 2.5 GB.
readonly LARAVEL_RUST_ENV="CARGO_HOME=${LARAVEL_RUST_ROOT}/.cargo-home CARGO_BUILD_JOBS=2 CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0";

# The app's binary: target/debug/<the package's name>, linked here once it is built.
readonly LARAVEL_RUST_BIN='target/debug/webship-app';

# How the app is served once it is built: it waits for the build (.ready), trusts the forwarded headers of the
# runtime's proxy (the app is served over HTTPS there) and listens on its port.
readonly LARAVEL_RUST_SERVE="while [ ! -f ${LARAVEL_RUST_ROOT}/.ready ]; do sleep 2; done; cd ${LARAVEL_RUST_ROOT} && TRUSTED_PROXIES=* SERVER_HOST=0.0.0.0 SERVER_PORT=${LARAVEL_RUST_PORT} exec ./${LARAVEL_RUST_BIN} serve";

# The runtime of the project in this folder, or of a new build (--runtime, else the workspace's setting, else
# DDEV). A core without the runtime layer has DDEV only.
function laravel_rust_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

# The address of the app in this folder: https://<name>.ddev.site on DDEV, the runtime's own elsewhere.
function laravel_rust_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

# A command in the app's web container, with the Cargo settings above for every part of it (a && b).
function laravel_rust_exec() {
  ddev exec "export ${LARAVEL_RUST_ENV} ; $1" ;
}

# The default accounts, the ones a scenario logs in as. The test app has no roles: what tells two
# accounts apart is whether the address is verified, so that is the "role" here. Accounts are
# configuration, created once on the app; a test suite never creates or deletes one.
#   member      a verified account: the dashboard and every settings page
#   unverified  an account whose address is not verified: the app keeps it on the verification notice
function set_laravel_rust_users() {
  users=(member unverified);
  local user ;
  for user in "${users[@]}" ; do
    printf -v "user_${user}_name" '%s' "${user}" ;
    printf -v "user_${user}_mail" '%s' "${user}@example.com" ;
    printf -v "user_${user}_password" '%s' 'dD.123123ddd' ;
  done
  user_member_role='verified' ;
  user_unverified_role='unverified' ;
}

# Is this folder an app of the Rust edition? On DDEV the builder leaves .ddev/config.laravel-rust.yaml in it; on another
# runtime the project's x-webship block says `platform: laravel-rust` (the core's rt_is_platform reads both).
function laravel_rust_is_project() {
  local project_path="$1";
  if declare -f rt_is_platform > /dev/null ; then
    rt_is_platform "${project_path}" laravel-rust ;
    return $? ;
  fi
  [ -f "${project_path}/.ddev/config.laravel-rust.yaml" ] ;
}

# Go to the project a tool was asked about, or say why not.
function laravel_rust_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! laravel_rust_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not an app of the Rust edition (it has no .ddev/config.laravel-rust.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# What the container tool is told about the app: Rust and the CLI in the web image, the router sends
# the project's address to the app's port, the app runs as a daemon of the web container once the
# build has finished, the crates and the build stay in the project (.cargo-home/), and each container is capped.
function laravel_rust_write_ddev_config() {
  local project_path="$1" cli_version="$2";
  mkdir -p "${project_path}/.ddev/web-build" || return 1 ;
  cat > "${project_path}/.ddev/config.laravel-rust.yaml" <<YAMLEOF
# Laravel's Rust edition in this project. Written by the builder of the workspace's laravel-rust plugin;
# build again rather than editing by hand. The web container serves no files of its own: the router
# sends ports 80 and 443 of the project's address to the app, which the web container runs as a
# daemon once the build has finished (.ready).
web_extra_exposed_ports:
  - name: laravel-rust
    container_port: ${LARAVEL_RUST_PORT}
    http_port: 80
    https_port: 443
web_extra_daemons:
  - name: laravel-rust
    command: "bash -c '${LARAVEL_RUST_SERVE}'"
    directory: ${LARAVEL_RUST_ROOT}
web_environment:
  - CARGO_HOME=${LARAVEL_RUST_ROOT}/.cargo-home
  - CARGO_BUILD_JOBS=2
  - CARGO_INCREMENTAL=0
  - CARGO_PROFILE_DEV_DEBUG=0
YAMLEOF
  cat > "${project_path}/.ddev/docker-compose.laravel-rust.yaml" <<'YAMLEOF'
# The memory of each container of the project, capped. Written by the laravel-rust builder.
services:
  web:
    mem_limit: 2560m
  db:
    mem_limit: 512m
YAMLEOF
  cat > "${project_path}/.ddev/web-build/Dockerfile.laravel-rust" <<DOCKEREOF
# Rust ${LARAVEL_RUST_RUST_VERSION} (with a C linker) and the installer's CLI ${cli_version}, in the web image. Written by
# the laravel-rust builder of the workspace.
ENV RUSTUP_HOME=/usr/local/rustup
RUN (apt-get update || true) && apt-get install -y --no-install-recommends build-essential pkg-config && rm -rf /var/lib/apt/lists/* \\
    && curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | CARGO_HOME=/usr/local/cargo sh -s -- -y --profile minimal --default-toolchain ${LARAVEL_RUST_RUST_VERSION} --no-modify-path \\
    && chmod -R a+rwX /usr/local/rustup /usr/local/cargo \\
    && ln -sf /usr/local/cargo/bin/cargo /usr/local/cargo/bin/rustc /usr/local/bin/ \\
    && curl -fsSL "https://github.com/laravel/cli-releases/releases/download/v${cli_version}/laravel-cli-x86_64-unknown-linux-musl.tar.xz" \\
       | tar -xJ -C /usr/local/bin --strip-components=1 laravel-cli-x86_64-unknown-linux-musl/laravel
DOCKEREOF
}

# The same on a runtime that is not DDEV, through the core's layer (webship/workspace#841, #1044): the project is
# claimed for this plugin, its web image is Rust's own at the pinned version with Node.js and the installer's CLI on
# top, the layer runs the app's server, and each container is capped.
function laravel_rust_write_runtime_config() {
  local cli_version="$1" ;
  if ! declare -f rt_stack > /dev/null || ! declare -f rt_serve > /dev/null ; then
    echo "--runtime $(laravel_rust_runtime) needs a Webship Workspace whose runtimes take an application's own stack (webship/workspace#841): update the workspace, or build on DDEV." ;
    return 1 ;
  fi
  rt_claim laravel-rust || return 1 ;
  # Rust's own image, pinned: it has a C linker.
  rt_stack image "rust:${LARAVEL_RUST_RUST_VERSION}-bookworm" || return 1 ;
  rt_web_build laravel-rust <<DOCKEREOF || return 1
# Node.js ${LARAVEL_RUST_NODE_VERSION} and the installer's CLI ${cli_version}, on Rust's image. Written by the laravel-rust builder.
RUN (command -v xz > /dev/null || (apt-get update && apt-get install -y --no-install-recommends xz-utils && rm -rf /var/lib/apt/lists/*)) \\
    && curl -fsSL "https://nodejs.org/dist/v${LARAVEL_RUST_NODE_VERSION}/node-v${LARAVEL_RUST_NODE_VERSION}-linux-x64.tar.xz" | tar -xJ -C /usr/local --strip-components=1 \\
    && curl -fsSL "https://github.com/laravel/cli-releases/releases/download/v${cli_version}/laravel-cli-x86_64-unknown-linux-musl.tar.xz" \\
       | tar -xJ -C /usr/local/bin --strip-components=1 laravel-cli-x86_64-unknown-linux-musl/laravel
DOCKEREOF
  rt_serve "${LARAVEL_RUST_PORT}" "${LARAVEL_RUST_SERVE}" || return 1 ;
  if declare -f rt_memory > /dev/null ; then
    rt_memory web 2560m && rt_memory db 512m || return 1 ;
  fi
}

# Set keys of the app's .env, each where the file has it (commented out or not), else at the end.
function laravel_rust_dotenv_set() {
  python3 - "$@" <<'PYEOF'
import re, sys
path, pairs = sys.argv[1], [a.split('=', 1) for a in sys.argv[2:]]
lines = open(path).read().split('\n')
if lines and lines[-1] == '':
    lines.pop()
for key, value in pairs:
    if re.search(r'[\s#"\'$\\]', value):
        value = '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'
    found = [i for i, l in enumerate(lines) if re.match(r'^\s*#?\s*' + re.escape(key) + r'\s*=', l)]
    if found:
        lines[found[0]] = key + '=' + value
    else:
        lines.append(key + '=' + value)
open(path, 'w').write('\n'.join(lines) + '\n')
PYEOF
}

# The step pack's test app, into .webship-test-app/ of the project: from a folder named by
# WEBSHIP_LARAVEL_RUST_TEST_APP (a checkout of the pack's test-app/), else from the pack on npm,
# unpacked in the web container.
function laravel_rust_fetch_test_app() {
  local project_path="$1" ;
  rm -rf "${project_path}/.webship-test-app" ;
  if [ -n "${WEBSHIP_LARAVEL_RUST_TEST_APP:-}" ] ; then
    [ -x "${WEBSHIP_LARAVEL_RUST_TEST_APP}/apply.sh" ] || { echo "${WEBSHIP_LARAVEL_RUST_TEST_APP} is not the test-app/ folder of the step pack (no apply.sh)." ; return 1 ; } ;
    cp -R "${WEBSHIP_LARAVEL_RUST_TEST_APP}" "${project_path}/.webship-test-app" ;
    return $? ;
  fi
  ddev exec "mkdir -p /tmp/webship-pack && cd /tmp/webship-pack && npm pack --silent '${LARAVEL_RUST_STEPS_PACKAGE}@${LARAVEL_RUST_STEPS_VERSION}' > /dev/null && tar -xzf *.tgz && cp -R package/test-app ${LARAVEL_RUST_ROOT}/.webship-test-app && rm -rf /tmp/webship-pack" ;
}

# Compile the app and build its front end, in the web container.
function laravel_rust_compile() {
  laravel_rust_exec 'npm run build > /dev/null && cargo build && ln -sf "$(grep -m1 "^name" Cargo.toml | cut -d\" -f2)" '"${LARAVEL_RUST_BIN}" ;
}

# Wait until the app answers on its own port.
function laravel_rust_wait() {
  local attempt ;
  for attempt in $(seq 1 60) ; do
    ddev exec "curl -fs -o /dev/null http://127.0.0.1:${LARAVEL_RUST_PORT}/up" > /dev/null 2>&1 && return 0 ;
    sleep 2 ;
  done
  echo "The app did not start; the end of its log:" ;
  if [ "$(laravel_rust_runtime)" == 'ddev' ] ; then
    ddev exec "supervisorctl tail webextradaemons:laravel-rust stderr" 2>/dev/null ;
  else
    ddev logs 2>/dev/null | tail -n 30 ;
  fi
  return 1 ;
}

# Start the app again, and wait for it: DDEV's daemon of the web container, or on another runtime the web
# container itself (the layer starts the app's server with it).
function laravel_rust_restart() {
  if [ "$(laravel_rust_runtime)" == 'ddev' ] ; then
    ddev exec "supervisorctl restart webextradaemons:laravel-rust" > /dev/null || return 1 ;
  else
    ddev restart > /dev/null || return 1 ;
  fi
  laravel_rust_wait ;
}

# Write accounts through the app's own seeder, so a password is hashed by the app. Reads lines of
# "name|email|verified" (or "unverified") on standard input; the password is the first argument.
# The password travels in the environment of the one command, never into a file of the project.
function laravel_rust_seed_accounts() {
  local password="$1" list ;
  list="$(cat)" ;
  [ -n "${list}" ] || return 0 ;
  ddev exec "WEBSHIP_ACCOUNT_PASSWORD=$(printf '%q' "${password}") WEBSHIP_ACCOUNTS=$(printf '%q' "${list}") ./${LARAVEL_RUST_BIN} db:seed -n --force" > /dev/null ;
}

# Build an app of the Rust edition from nothing: the containers, the app made by the installer, the
# step pack's test app on it, the database migrated, and with --install its first account.
function laravel_rust_build() {
  trim_project_name ;
  local base_url runtime mail_host='127.0.0.1' ;
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  runtime="$(laravel_rust_runtime)" ;
  case "${runtime}" in
    ddev|docker|podman) ;;
    *) echo "--runtime ${runtime}: the Rust edition's builder runs on DDEV, Docker Compose (docker) or Podman (podman)." ; exit 1 ;;
  esac
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  local cli_version="${CLI_VERSION:-${site_cli_version:-${LARAVEL_RUST_CLI_VERSION}}}" ;
  local framework_version="${FRAMEWORK_VERSION:-${site_framework_version:-}}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # A generic web server: no nginx and no PHP are started. The database is PostgreSQL, the default
  # of the Rust edition.
  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --database=postgres:17 --nodejs-version=$(ddev_nodejs_version) || exit 1 ;
  if [ "${runtime}" == 'ddev' ] ; then
    laravel_rust_write_ddev_config "${project_path}" "${cli_version}" || exit 1 ;
  else
    # The runtime's mail catcher is a service of the project's own stack.
    mail_host='mail' ;
    laravel_rust_write_runtime_config "${cli_version}" || exit 1 ;
  fi
  # The address is the runtime's to say, once the project is configured.
  base_url="$(laravel_rust_url)" ;
  ddev_up start -y || exit 1 ;

  echo "Making the app with the installer ($(ddev exec 'laravel --version' 2>/dev/null | tr -d '\r')). This takes a few minutes." ;
  # The CLI compiles the app as its last step and reports a compile that failed but leaves the app;
  # the build below compiles it again and fails for real.
  laravel_rust_exec 'laravel new temp --rust' ;
  ddev exec "test -f temp/Cargo.toml && cp -a temp/. ./ && rm -rf temp" || { echo "laravel new made no app." ; exit 1 ; } ;
  if [ -n "${framework_version}" ] ; then
    laravel_rust_exec "cargo update -p laravel-rust --precise ${framework_version#v}" || { echo "The framework could not be pinned at ${framework_version}." ; exit 1 ; } ;
  fi
  printf '.cargo-home/\n.ready\n.webship-test-app/\n' >> .gitignore ;

  if [ "${TEST_APP}" == 'yes' ] ; then
    echo "Putting the step pack's test app on it (the accounts pages, the mailer, the seeder)." ;
    laravel_rust_fetch_test_app "${project_path}" || { echo "The test app could not be fetched." ; exit 1 ; } ;
    ddev exec 'bash .webship-test-app/apply.sh .' > /dev/null || { echo "The test app could not be put on the app." ; exit 1 ; } ;
    rm -rf "${project_path}/.webship-test-app" ;
  fi

  # The container's database (db/db/db on the host db), its mail catcher, mail sent as the request
  # runs, and the project's address: the stack's own values, nothing personal.
  laravel_rust_dotenv_set .env "DATABASE_URL=postgres://db:db@db/db" QUEUE_CONNECTION=sync "APP_URL=${base_url}" ;
  # The test app brings an SMTP mailer for the project's mail catcher; the installer's app keeps its own (log).
  if [ "${TEST_APP}" == 'yes' ] ; then
    laravel_rust_dotenv_set .env MAIL_MAILER=smtp "MAIL_HOST=${mail_host}" MAIL_PORT=1025 ;
  fi
  if [ "${PRODUCTION}" == 'yes' ] ; then
    laravel_rust_dotenv_set .env APP_ENV=production APP_DEBUG=false ;
  fi

  echo "Compiling the app and building its front end." ;
  laravel_rust_compile || { echo "The build of the app failed." ; exit 1 ; } ;
  ddev exec "./${LARAVEL_RUST_BIN} migrate -n --force" > /dev/null || { echo "The migrations failed." ; exit 1 ; } ;
  touch "${project_path}/.ready" ;
  # The server waits for .ready: it starts now, on every runtime.
  laravel_rust_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    if [ "${TEST_APP}" == 'yes' ] ; then
      printf '%s|%s|verified\n' "${account_name}" "${account_mail}" | laravel_rust_seed_accounts "${account_pass}" \
        || { echo "The workspace account could not be written." ; exit 1 ; } ;
      if [ "${ADD_USERS}" == 'yes' ] ; then
        set_laravel_rust_users ;
        add_laravel_rust_users ;
        cd "${project_path}" || exit 1 ;
      fi
      echo "${doc_name} ${PROJECT_NAME} has been installed: $(laravel_rust_version) with the step pack's test app.";
      echo "Go to ${base_url}/login and log in as ${account_mail}";
    else
      [ "${ADD_USERS}" == 'yes' ] && echo "--add-users needs the test app: the installer's app has no accounts pages." ;
      echo "${doc_name} ${PROJECT_NAME} has been installed: $(laravel_rust_version), as the installer makes it.";
      echo "Go to ${base_url}";
    fi
  else
    [ "${ADD_USERS}" == 'yes' ] && echo "--add-users needs --install." ;
    echo "${doc_name} ${PROJECT_NAME} is ready: $(laravel_rust_version)." ;
    echo "Go to ${base_url}";
  fi

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The framework the app runs on, as its Cargo.lock has it.
function laravel_rust_version() {
  local version ;
  version="$(grep -A1 '^name = "laravel-rust"$' Cargo.lock 2>/dev/null | sed -n 's/^version = "\(.*\)"$/\1/p' | head -1)" ;
  echo "Laravel for Rust ${version:-(unknown)}" ;
}

# Create the default accounts through the app. An account that is already there gets its name,
# password and state back. The list is loaded by the caller (set_laravel_rust_users): the core's
# add_users, the builder, the CLI tool. Every default account shares one password.
function add_laravel_rust_users() {
  laravel_rust_enter_project || return 1 ;
  local user user_name user_mail user_password user_role lines="" password="" ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail";
    user_password="user_${user}_password"; user_role="user_${user}_role";

    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!user_name}";
    echo "      User mail: ${!user_mail}";
    echo "  User password: ${!user_password}";
    echo "     User state: ${!user_role:-verified}";
    echo " ================================================================= ";

    lines="${lines}${!user_name}|${!user_mail}|${!user_role:-verified}"$'\n' ;
    password="${!user_password}" ;
  done
  printf '%s' "${lines}" | laravel_rust_seed_accounts "${password}" || { echo "The accounts could not be written." ; return 1 ; } ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# Delete the default accounts, in the container's database.
function cancel_laravel_rust_users() {
  laravel_rust_enter_project || return 1 ;
  local user user_name user_mail mails="" ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!user_name}";
    echo " ================================================================= ";
    mails="${mails:+${mails},}'${!user_mail}'" ;
  done
  ddev exec "PGPASSWORD=db psql -h db -U db -d db -qtc \"delete from users where email in (${mails})\"" > /dev/null \
    && echo "  deleted: ${mails//\'/}" ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# What cmd-tools-laravel-rust-cli.sh does: the first of --run, --rebuild, --production, --debug,
# --add-users, --cancel-users that was asked for; with none of them, what the app is. (The Rust edition has no
# maintenance mode yet: no down or up.)
function laravel_rust_cli_tool() {
  trim_project_name ;
  laravel_rust_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y || exit 1 ;
  fi

  if [ ! "${RUN}" == '_none_' ] ; then
    # Unquoted on purpose: --run "route:list" is a command and its arguments.
    ddev exec ./${LARAVEL_RUST_BIN} ${RUN} ;
    exit $? ;
  fi

  if [ "${REBUILD}" == 'yes' ] ; then
    laravel_rust_compile && ddev exec "./${LARAVEL_RUST_BIN} migrate -n --force" && laravel_rust_restart ;
  elif [ "${PRODUCTION}" == 'yes' ] ; then
    laravel_rust_dotenv_set .env APP_ENV=production APP_DEBUG=false && laravel_rust_restart && echo "Running as a live app runs (APP_ENV=production, APP_DEBUG=false)." ;
  elif [ "${DEBUG}" == 'yes' ] ; then
    laravel_rust_dotenv_set .env APP_ENV=local APP_DEBUG=true && laravel_rust_restart && echo "Running in debug mode (APP_ENV=local, APP_DEBUG=true)." ;
  elif [ "${ADD_USERS}" == 'yes' ] ; then
    set_laravel_rust_users ;
    add_laravel_rust_users ;
  elif [ "${CANCEL_USERS}" == 'yes' ] ; then
    set_laravel_rust_users ;
    cancel_laravel_rust_users ;
  else
    echo "${doc_name}/${PROJECT_NAME}: $(laravel_rust_version) at $(laravel_rust_url)" ;
    grep -E '^APP_(ENV|DEBUG)=' .env ;
    echo "" ; echo "Accounts:" ;
    ddev exec "PGPASSWORD=db psql -h db -U db -d db -qtAc \"select name || ' <' || email || '>' || case when email_verified_at is null then ' (address not verified)' else '' end from users order by id\"" 2>/dev/null | sed 's/^/  /' ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of an app of the Rust edition. The core's testing_configure
# calls this in the project folder once webship-js is scaffolded and before the dependencies are
# installed; for a project that is not one, it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's
# own (the pack loads the shared steps of @webship-js/laravel-steps itself), gives cucumber.js the
# users registry of the default accounts, the mailbox of the project and the tags that keep the
# pack's lanes out of a normal run, and writes a first feature when the project has none of its own.
# Every part is skipped when it is already there, so a second run adds what the first missed and
# never resets a suite.
function testing_configure_laravel_rust() {
  local project_path="$1";
  laravel_rust_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Laravel Rust: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the step pack of the Rust edition (${LARAVEL_RUST_STEPS_PACKAGE} ${LARAVEL_RUST_STEPS_VERSION}).";
  set_laravel_rust_users ;
  local registry="" user user_name user_mail user_password ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail"; user_password="user_${user}_password";
    registry="${registry}${user}|${!user_mail}|${!user_password}|${!user_name}"$'\n' ;
  done

  python3 - "${project_path}" "${LARAVEL_RUST_STEPS_PACKAGE}" "${LARAVEL_RUST_STEPS_VERSION}" 'LARAVEL_RUST' "${registry}" <<'PYEOF' || return 1
import json, os, re, sys

project, pack, version, prefix, registry = sys.argv[1:6]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=4) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  cucumber.js: the step definitions of %s' % pack)

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's lanes need the app in another state (@maintenance: down; @debug-page: APP_DEBUG=true),",
            pad + "// and its assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail and not @maintenance and not @debug-page',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags that keep the lanes of the pack out of a normal run')

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
pad = world.group(1) + '  '
additions = []
if not re.search(r"^[ \t]*mailUrl:", src, re.M):
    additions += [
        pad + "// The mailbox that catches the mail of the app (the password reset and verification steps read it).",
        pad + "mailUrl: process.env.MAIL_URL || (process.env.LAUNCH_URL || '').replace(/\\/+$/, '') + ':8026',",
    ]
if not re.search(r"^[ \t]*maintenanceSecret:", src, re.M):
    additions += [
        pad + "// The secret of a maintenance mode's bypass (the Rust edition has none yet).",
        pad + "maintenanceSecret: process.env.MAINTENANCE_SECRET || 'webship-maintenance-bypass',",
    ]
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    rows = [r.split('|') for r in registry.splitlines() if r.strip()]
    additions += [
        pad + "// The users registry: a handle a scenario reads, mapped to an account of this app (the default",
        pad + "// accounts: cmd-tools-add-users.sh). Override one with %s_<HANDLE>_EMAIL and %s_<HANDLE>_PASSWORD." % (prefix, prefix),
        pad + "users: {",
    ]
    for handle, email, password, name in rows:
        env = '%s_%s' % (prefix, handle.upper())
        additions.append(pad + "  %s: { email: process.env.%s_EMAIL || '%s', password: process.env.%s_PASSWORD || '%s', name: '%s' }," % (handle, env, email, env, password, name))
    additions.append(pad + "},")
    print('  cucumber.js: the users registry (%s)' % ', '.join(r[0] for r in rows))
if additions:
    src = src[:world.end()] + '\n' + '\n'.join(additions) + src[world.end():]

# The app's package.json says "type": "module" (Vite's convention), so node reads every .js file of
# the app as an ES module: the CommonJS cucumber.js the scaffold writes cannot load there, and
# neither can the step definitions under tests/. cucumber.js becomes an ES module that exports the
# same default profile, and tests/ gets a package.json of its own that keeps its .js files CommonJS.
if pkg.get('type') == 'module':
    if re.search(r"^module\.exports\s*=\s*\{", src, re.M) and not re.search(r"^export default ", src, re.M):
        src = re.sub(r"^module\.exports\s*=\s*\{", "// The app's package.json says \"type\": \"module\": this file is an ES module, the profiles stay as they were.\nconst config = {", src, count=1, flags=re.M)
        src = src.rstrip() + '\n\nexport default config.default;\n'
        print('  cucumber.js: an ES module (the package.json of the app says "type": "module")')
    tests_pkg = project + '/tests/package.json'
    if not os.path.exists(tests_pkg):
        os.makedirs(project + '/tests', exist_ok=True)
        open(tests_pkg, 'w').write(json.dumps({'type': 'commonjs'}, indent=2) + '\n')
        print('  tests/package.json: the step definitions under tests/ stay CommonJS')

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the app yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/laravel-rust/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the app" ;
  fi

  # The scenarios log in as the default accounts: make sure an app with the test app has them.
  if [ -f "${project_path}/database/seeders/mod.rs" ] && grep -q WEBSHIP_ACCOUNTS "${project_path}/database/seeders/mod.rs" ; then
    ( add_laravel_rust_users > /dev/null ) && echo "  the default accounts are on the app (${users[*]})" ;
  fi
}
