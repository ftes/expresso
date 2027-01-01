#!/bin/bash
# Prepare a remote Claude Code session to compile and to test this project.
#
# A local machine gets its tools from the Nix shell in flake.nix. Therefore this
# hook stops immediately when the session is not a remote session.
#
# The hook gives the session the versions of `.tool-versions`. The apt packages
# of the container are older, so each tool comes from a prebuilt archive.
# Therefore a command in a session and the same command in the workflow give the
# same result.
set -euo pipefail

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

# Keep these versions in agreement with `.tool-versions` and with
# `.github/workflows/check.yml`.
OTP_VERSION="29.2"
ELIXIR_VERSION="1.20.5"
NODE_VERSION="24.22.3"
ZIG_VERSION="0.16.0"

# Keep this version in agreement with `.github/workflows/check.yml`.
D2_VERSION="0.7.1"

# The OTP release of the Elixir build. Elixir publishes one build for each OTP
# release, and the build must agree with the Erlang archive.
OTP_RELEASE="29"

OTP_DIR="/opt/otp"
ELIXIR_DIR="/opt/elixir"
NODE_DIR="/opt/node"
ZIG_DIR="/opt/zig"
D2_DIR="/opt/d2"

# The Erlang archive and the Node archive are builds for one target. A container
# of a different target needs different archives, and the versions above then
# give a file that does not exist.
if [ "$(uname -m)" != "x86_64" ] || ! grep -q 'VERSION_ID="24.04"' /etc/os-release; then
  echo "This hook needs Ubuntu 24.04 on x86_64. See docs/development/toolchain.md." >&2
  exit 1
fi

# The tools that read an archive. The container gives libncurses and libssl,
# which Erlang needs at run time.
if ! command -v curl >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1 ||
  ! command -v xz >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq curl unzip xz-utils
fi

# Erlang. The archive holds dialyzer, which `mix check` needs. `Install` writes
# the absolute path of the directory into each start script.
if [ "$(cat "${OTP_DIR}/releases/${OTP_RELEASE}/OTP_VERSION" 2>/dev/null || true)" != "${OTP_VERSION}" ]; then
  tmp_dir="$(mktemp -d)"
  curl -sSfL -o "${tmp_dir}/otp.tar.gz" \
    "https://builds.hex.pm/builds/otp/amd64/ubuntu-24.04/OTP-${OTP_VERSION}.tar.gz"
  rm -rf "${OTP_DIR}"
  mkdir -p "${OTP_DIR}"
  tar -xzf "${tmp_dir}/otp.tar.gz" --strip-components=1 -C "${OTP_DIR}"
  (cd "${OTP_DIR}" && ./Install -minimal "${OTP_DIR}" >/dev/null)
  rm -rf "${tmp_dir}"
fi

export PATH="${OTP_DIR}/bin:${PATH}"

# Elixir. The build is one zip archive for the OTP release above.
if [ "$("${ELIXIR_DIR}/bin/elixir" --short-version 2>/dev/null || true)" != "${ELIXIR_VERSION}" ]; then
  tmp_dir="$(mktemp -d)"
  curl -sSfL -o "${tmp_dir}/elixir.zip" \
    "https://builds.hex.pm/builds/elixir/v${ELIXIR_VERSION}-otp-${OTP_RELEASE}.zip"
  rm -rf "${ELIXIR_DIR}"
  mkdir -p "${ELIXIR_DIR}"
  unzip -q -o "${tmp_dir}/elixir.zip" -d "${ELIXIR_DIR}"
  rm -rf "${tmp_dir}"
fi

export PATH="${ELIXIR_DIR}/bin:${PATH}"

# Node. The container gives an older Node, and the type check and the tests must
# run on the version of `.tool-versions`.
if [ "$("${NODE_DIR}/bin/node" --version 2>/dev/null || true)" != "v${NODE_VERSION}" ]; then
  tmp_dir="$(mktemp -d)"
  curl -sSfL -o "${tmp_dir}/node.tar.xz" \
    "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz"
  rm -rf "${NODE_DIR}"
  mkdir -p "${NODE_DIR}"
  tar -xJf "${tmp_dir}/node.tar.xz" --strip-components=1 -C "${NODE_DIR}"
  rm -rf "${tmp_dir}"
fi

export PATH="${NODE_DIR}/bin:${PATH}"

# Zig. Zigler needs it to compile the GIF encoder of `tools/` in dev and in
# test. A failed download gives a warning, and the hook continues. `mix compile`
# then fails.
#
# The script of the workflow installs Zig. It downloads Zig from a community
# mirror, and it makes sure of the SHA-256. `docs/development/ci.md` tells more in
# "Zig in the workflow".
repository="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
if [ "$("${ZIG_DIR}/zig" version 2>/dev/null || true)" != "${ZIG_VERSION}" ]; then
  if ! "${repository}/.github/actions/setup-zig/install.sh" "${ZIG_VERSION}" "${ZIG_DIR}"; then
    echo "The hook did not get Zig ${ZIG_VERSION}. mix compile needs it." >&2
  fi
fi

export PATH="${ZIG_DIR}:${PATH}"

# Graphviz. The tests with the tag `:graphviz` run `dot`, and a remote session
# and the workflow both run Ubuntu 24.04, so `apt-get` gives both the same
# version. `docs/development/graph-tools.md` gives the details. A failed install
# gives a warning, and the hook continues.
if ! command -v dot >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  if ! { apt-get update -qq && apt-get install -y -qq graphviz; } >/dev/null 2>&1; then
    echo "The hook did not get Graphviz. mix test --only graphviz needs it." >&2
  fi
fi

# D2. The tests with the tag `:d2` run `d2`. The proxy of a remote session
# refuses a download from a repository that the session does not hold, such as
# a release of D2 on GitHub, and it lets Go get the modules. Therefore the hook
# builds D2 with Go, and it removes the caches of Go after the build. A failed
# build gives a warning, and the hook continues.
if ! "${D2_DIR}/d2" --version 2>/dev/null | grep -q "^v${D2_VERSION}"; then
  go="$(command -v go || echo /usr/local/go/bin/go)"
  tmp_dir="$(mktemp -d)"
  if ! GOBIN="${D2_DIR}" GOPATH="${tmp_dir}/go" GOCACHE="${tmp_dir}/cache" GOFLAGS=-modcacherw \
    "${go}" install "oss.terrastruct.com/d2@v${D2_VERSION}" >/dev/null 2>&1; then
    echo "The hook did not get D2 ${D2_VERSION}. mix test --only d2 needs it." >&2
  fi
  rm -rf "${tmp_dir}"
fi

export PATH="${D2_DIR}:${PATH}"

# The container gives a latin1 name encoding, and Elixir expects utf8. The
# language gives the tools a utf8 output.
export ELIXIR_ERL_OPTIONS="+fnu"
export LANG="C.UTF-8"

# Keep the tools on the path for each command of the session.
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  {
    echo "export PATH=\"${OTP_DIR}/bin:${ELIXIR_DIR}/bin:${NODE_DIR}/bin:${ZIG_DIR}:${D2_DIR}:\$PATH\""
    echo 'export ELIXIR_ERL_OPTIONS="+fnu"'
    echo 'export LANG="C.UTF-8"'
  } >> "${CLAUDE_ENV_FILE}"
fi

# The browser tests of `mix test --only e2e` use the Chromium of the container.
# Playwright does not find it at its own path, so the tests read the path from
# EXPRESSO_CHROMIUM. `docs/development/browser-tests.md` gives the details.
if [ -x /opt/pw-browsers/chromium ]; then
  export EXPRESSO_CHROMIUM="/opt/pw-browsers/chromium"
  if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
    echo 'export EXPRESSO_CHROMIUM="/opt/pw-browsers/chromium"' >> "${CLAUDE_ENV_FILE}"
  fi
fi

# The check and the export start Chrome with its sandbox. The container runs as
# root, where the sandbox of Chrome cannot start, so the session opts out.
# `docs/reference/check-option.md` gives the details.
export EXPRESSO_NO_SANDBOX="1"
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  echo 'export EXPRESSO_NO_SANDBOX="1"' >> "${CLAUDE_ENV_FILE}"
fi

cd "${CLAUDE_PROJECT_DIR:-.}"

# An archive of Hex or of rebar from a different OTP release does not load.
# Therefore the hook writes the archive again for each toolchain.
mix local.hex --force
mix local.rebar --force
mix deps.get
mix compile

# The tools for the presenter script. `mix compile` does not need them, and the
# type check and the tests do. package.json pins each version.
npm install --no-audit --no-fund

echo "Expresso: $(elixir --version | tail -1), $(node --version), Zig $(zig version 2>/dev/null || echo "missing") is ready."
