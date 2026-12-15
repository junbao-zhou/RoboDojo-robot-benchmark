#!/usr/bin/env bash
set -eo pipefail

# Ubuntu: bash scripts/install-ubuntu.sh [--from STEP]
# Requires uv, Git, cmake, build-essential and ffmpeg.
repository="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
environment="$repository/.venv-ubuntu"
installer="$repository/scripts/install.sh"
steps=(
    base_deps
    isaacsim
    isaaclab
    curobo
)
if (( $# )) && [[ $# != 2 || $1 != --from || ! $2 =~ ^(base_deps|isaacsim|isaaclab|curobo)$ ]]; then
    echo "Usage: bash $0 [--from {base_deps|isaacsim|isaaclab|curobo}]" >&2
    exit 2
fi

cd "$repository"
for package in cmake build-essential ffmpeg; do
    dpkg -s "$package" 2>/dev/null | grep -q '^Status: install ok installed' || {
        echo "Install the missing system package with sudo apt-get install $package" >&2
        exit 1
    }
done
if [[ ! -d "$environment" ]]; then
    uv venv --python 3.11 --seed "$environment"
fi
unset CONDA_PREFIX CONDA_DEFAULT_ENV
source "$environment/bin/activate"
export PIP_REQUIRE_VIRTUALENV=1
python -c 'import sys; sys.exit(0 if sys.prefix == sys.argv[1] and sys.version_info[:2] == (3, 11) else "Expected Python 3.11 in .venv-ubuntu")' "$environment"

for module in XPolicyLab third_party/IsaacLab third_party/curobo; do
    if [[ ! -e "$module/.git" ]]; then
        git -c core.autocrlf=false submodule update --init -- "$module"
    fi
done

# Normalize line endings and load only the upstream installation functions.
grep -q '^# .*Entry point' "$installer" || exit 1
source <(sed -e 's/\r$//' -e '/^# .*Entry point/,$d' "$installer")
SCRIPT_DIR="$repository/scripts"
CURRENT_DIR="$repository"
export OMNI_KIT_ACCEPT_EULA=YES
start="${2:-base_deps}"
for step in "${steps[@]}"; do
    if [[ "$step" == "$start" ]]; then
        start=""
    fi
    if [[ -z "$start" ]]; then
        "setup_$step"
    fi
done
