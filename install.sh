#!/usr/bin/env bash
#
# Set up a machine from scratch:
#
#   curl -fsSL https://raw.githubusercontent.com/zuhaibz/dotfiles/main/install.sh | bash
#
# See what it would do without touching anything:
#
#   curl -fsSL https://raw.githubusercontent.com/zuhaibz/dotfiles/main/install.sh | bash -s -- --dry-run
#
# Safe to re-run — every step is idempotent.

set -Eeuo pipefail

# Honors $DOTFILES_DIR; otherwise the canonical dev dir ("Aligning" below
# guarantees it resolves on every machine)
DOTFILES="${DOTFILES_DIR:-$HOME/Developer/dotfiles}"
DRY_RUN=false
prompt=true
karabiner=0
omniwm=0
preferences=0

while [[ $# -gt 0 ]]; do
  case "$1" in
  -n | --dry-run) DRY_RUN=true; shift ;;
  --non-interactive) prompt=false; shift ;;
  --karabiner) karabiner=1; shift ;;
  --omniwm) omniwm=1; shift ;;
  --macos-preferences) preferences=1; shift ;;
  -h | --help)
    cat <<'USAGE'
install.sh — set up this machine from scratch

  -n, --dry-run   print each command instead of running it
  --non-interactive   skip the three optional Mac questions
  --karabiner         install Karabiner-Elements and link its config
  --omniwm            enable OmniWM config and login helpers
  --macos-preferences apply defaults and restart affected apps
  -h, --help          this

env: NO_COLOR, DOTFILES_DIR, MISE_ENV=devcontainer|ubuntu|arch
USAGE
    exit 0
    ;;
  *) printf 'unknown option: %s\n' "$1" >&2; exit 1 ;;
  esac
done

# ── Output ──────────────────────────────────────────────────────

# Plain text for pipes, NO_COLOR, and dumb terminals; the fun is opt-out.
BOLD=$'\033[1m' DIM=$'\033[2m' RESET=$'\033[0m'
BLUE=$'\033[94m' GREEN=$'\033[92m' YELLOW=$'\033[93m' RED=$'\033[91m'
MAGENTA=$'\033[95m' CYAN=$'\033[96m'
FANCY=true
if [[ ! -t 1 ]] || [[ -n "${NO_COLOR:-}" ]] || [[ "${TERM:-}" == "dumb" ]]; then
  for v in BOLD DIM RESET BLUE GREEN YELLOW RED MAGENTA CYAN; do printf -v "$v" ''; done
  FANCY=false
fi

banner() {
  [[ "$FANCY" == true ]] || { printf 'zuhaibz/dotfiles\n'; return; }
  cat <<EOF

   ${MAGENTA}┌────────────────────────────────────┐
   │${RESET}  ${CYAN}◆${RESET}  ${DIM}nicknisi${RESET} ${DIM}/${RESET} ${BOLD}dotfiles${RESET}            ${MAGENTA}│
   │${RESET}  ${DIM}a terminal, carefully over-tuned${RESET}  ${MAGENTA}│
   └────────────────────────────────────┘${RESET}
EOF
}

step() { printf '\n %s%s▸%s  %s%s%s\n' "$BOLD" "$BLUE" "$RESET" "$BOLD" "$1" "$RESET"; }

note() { printf '   %s%s%s\n' "$DIM" "$1" "$RESET"; }
die() { printf '\n %s✗%s %s\n' "$RED" "$RESET" "$1" >&2; exit 1; }

# Every mutating command goes through here so --dry-run has nothing to miss.
run() {
  if [[ "$DRY_RUN" == true ]]; then
    printf '   %s$ %s%s\n' "$DIM" "$*" "$RESET"
    return 0
  fi
  "$@"
}

# ── Setup ───────────────────────────────────────────────────────

banner
[[ "$DRY_RUN" == true ]] &&
  printf '\n %s%s dry run — nothing will be written%s\n' "$YELLOW" "$([[ "$FANCY" == true ]] && echo '☂' || echo '!')" "$RESET"

# Read from the terminal even when bash is reading this script from a pipe.
ask() {
  local answer
  [[ "$prompt" == true && "$DRY_RUN" == false && -t 1 ]] || return 1
  printf '%s [y/N] ' "$1"
  IFS= read -r answer </dev/tty || return 1
  case "$answer" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

os=$(uname -s)
profile=base
skip=dotfiles
if [[ "$os" == Darwin ]]; then
  profile=macos
  step "Optional Mac components (skipping leaves existing settings alone)"
  if [[ $karabiner == 1 ]] || ask "Install Karabiner-Elements and link keyboard remaps?"; then
    profile+=,karabiner
  fi
  if [[ $omniwm == 1 ]] || ask "Link OmniWM and start its monitor, agent and calendar login helpers?"; then
    profile+=,omniwm
    omniwm=1
  fi
  if [[ $preferences == 1 ]] || ask "Apply Finder, keyboard and trackpad defaults and restart Safari, Mail, Finder, Dock and SystemUIServer?"; then
    profile+=,preferences
  fi
elif [[ "$os" == Linux ]]; then
  if [[ ",${MISE_ENV:-}," == *,devcontainer,* ]]; then
    profile=devcontainer
  elif [[ -n ${WSL_DISTRO_NAME:-} || -n ${WSL_INTEROP:-} || ${MISE_ENV:-} == ubuntu ]] ||
       grep -qi microsoft /proc/sys/kernel/osrelease || grep -Eq '^ID="?ubuntu"?$' /etc/os-release; then
    profile=ubuntu
    command -v apt-get >/dev/null || die "The WSL profile requires Ubuntu with apt-get"
    step "Ubuntu terminal prerequisites"
    run sudo apt-get update
    run sudo apt-get install -y --no-install-recommends git git-lfs zsh curl ca-certificates openssh-client build-essential cmake bc unzip xz-utils file
  elif [[ -f /etc/arch-release ]] && command -v pacman >/dev/null; then
    profile=arch
  else
    die "Supported Linux targets are Arch and Ubuntu"
  fi
  if [[ "$profile" != arch ]]; then
    skip=packages,files,services,dotfiles
  fi
else
  die "Run on macOS, Arch Linux or Ubuntu"
fi
note "Mise profiles: $profile"

step "Checking for git"
if command -v git &>/dev/null; then
  note "$(git --version)"
else
  [[ "$(uname)" == "Darwin" ]] || die "install git, then re-run this script"
  note "not found, asking macOS for the Command Line Tools"
  run xcode-select --install
  die "re-run this script once the Command Line Tools finish installing"
fi

step "Aligning the dev directory"
# Keep both development directory conventions available.
# Whichever dev dir exists becomes physical and the other name symlinks to
# it, so both paths resolve on every machine and either convention works.
if [[ ! -e "$HOME/Developer" && -d "$HOME/code" ]]; then
  run ln -s code "$HOME/Developer"
elif [[ ! -e "$HOME/code" && -d "$HOME/Developer" ]]; then
  run ln -s Developer "$HOME/code"
elif [[ ! -e "$HOME/Developer" && ! -e "$HOME/code" ]]; then
  run mkdir "$HOME/Developer"
fi

step "Cloning the repo"
if [[ -d "$DOTFILES" ]]; then
  note "already at $DOTFILES"
else
  run git clone git@github.com:zuhaibz/dotfiles.git "$DOTFILES"
fi

step "Installing mise"
if command -v mise &>/dev/null; then
  note "$(mise --version 2>/dev/null | head -1)"
else
  run sh -c 'curl -fsSL https://mise.run | sh'
fi
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
[[ "$DRY_RUN" == true ]] || command -v mise &>/dev/null || die "mise is still not on PATH"

# Select only this run's profiles. Link once, after trust, even from inside the checkout.
export DOTFILES_DIR="$DOTFILES" MISE_ENV="$profile" DOTFILES_OMNIWM="$omniwm"
step "Trusting the checkout"
run mise trust "$DOTFILES"
step "Bootstrapping the machine"
run env "MISE_CONFIG_DIR=$DOTFILES/config/mise" mise -C "$DOTFILES" bootstrap --yes --skip-dirty --skip "$skip"

step "Applying dotfiles"
run mise -C "$DOTFILES" bootstrap dotfiles apply --yes

# ── Done ────────────────────────────────────────────────────────

if [[ "$DRY_RUN" == true ]]; then exit 0; fi
SIGNOFFS=(
  "Go forth and misconfigure something."
  "Your terminal is now insufferable. Congratulations."
  "That's the easy part done."
  "Somewhere, a default setting is crying."
)
printf '\n %s✓%s %s%s%s\n' "$GREEN" "$RESET" "$BOLD" "${SIGNOFFS[RANDOM % ${#SIGNOFFS[@]}]}" "$RESET"

cat <<EOF

 ${DIM}Open a new login shell to pick up the chsh, then configure Git:${RESET}

   ${CYAN}mise run setup-git${RESET}

EOF
