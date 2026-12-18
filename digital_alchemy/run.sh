#!/usr/bin/with-contenv bashio
# shellcheck shell=bash

# Install user configured/requested packages
if bashio::config.has_value 'packages'; then
    apk update \
        || bashio::exit.nok 'Failed updating Alpine packages repository indexes'

    for package in $(bashio::config 'packages'); do
        apk add "$package" \
            || bashio::exit.nok "Failed installing package ${package}"
    done
fi


# Fetch configuration options
APP_ROOT=$(bashio::config 'app_root')
APP_MAIN=$(bashio::config 'main')
RUN_MODE=$(bashio::config 'run_mode')

# Navigate to the app root
cd "${APP_ROOT}" || bashio::exit.nok "Could not navigate to application root: ${APP_ROOT}"
# Validate package.json exists
if [[ ! -f "package.json" ]]; then
  bashio::exit.nok "package.json not found in APP_ROOT:'${APP_ROOT}'"
fi

# Skip registry versions published in the last 48 hours (supply-chain cooldown).
MIN_RELEASE_AGE_SECS=$((48 * 60 * 60))

# Image build cannot see the deployed app, so honor package.json here.
# "packageManager": "bun@x.y.z" (optional Corepack hash) selects that Bun.
# Missing or non-bun packageManager keeps the Bun shipped in the image.
ensure_project_bun() {
  local package_manager requested current installer

  package_manager=$(jq -r '.packageManager // empty' package.json)
  [[ -z "${package_manager}" || "${package_manager}" != bun@* ]] && return 0

  if [[ ! "${package_manager}" =~ ^bun@([0-9]+\.[0-9]+\.[0-9]+) ]]; then
    bashio::exit.nok "package.json packageManager must be bun@x.y.z, got '${package_manager}'"
  fi

  requested="${BASH_REMATCH[1]}"
  current=$(bun --version)
  if [[ "${current}" == "${requested}" ]]; then
    return 0
  fi

  bashio::log.info "package.json requests Bun ${requested}; running Bun is ${current}. Installing bun-v${requested}..."
  # Match install.sh so the replacement lands on PATH at /usr/local/bin/bun.
  export BUN_INSTALL=/usr/local
  installer=$(mktemp)
  curl -fsSL https://bun.sh/install -o "${installer}" \
    || bashio::exit.nok "Failed downloading Bun installer"
  bash "${installer}" "bun-v${requested}" \
    || bashio::exit.nok "Failed installing Bun ${requested}"
  rm -f "${installer}"
  hash -r

  current=$(bun --version)
  if [[ "${current}" != "${requested}" ]]; then
    bashio::exit.nok "Bun ${requested} was requested but running version is ${current}"
  fi
}

if [[ "${RUN_MODE}" == "bun" ]]; then
  ensure_project_bun
  bun --version
  bun install --minimum-release-age "${MIN_RELEASE_AGE_SECS}"
  bun run "$APP_MAIN"
else
  corepack enable && corepack prepare yarn@stable --activate
  yarn config set compressionLevel mixed
  yarn config set nodeLinker node-modules
  yarn config set npmMinimalAgeGate "2d"
  yarn install


  # Extract package name from package.json
  PACKAGE_NAME=$(jq -r '.name' package.json)
  bashio::log.info "Starting ${PACKAGE_NAME}..."

  # Check run_mode and execute the corresponding command
  if [[ "${RUN_MODE}" == "tsx" ]]; then
    npx tsx "$APP_MAIN"
  else
    node "$APP_MAIN"
  fi
fi
