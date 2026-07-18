#!/usr/bin/env bash
# with-credential.sh — assemble a credential and pipe it to a consumer command
#
# This is the ONLY supported way to access an assembled credential.
# The credential NEVER appears on this script's stdout.
# Without a consumer command (after --), this script exits with an error.
#
# Usage:
#   with-credential.sh [OPTIONS] -- COMMAND [ARGS...]
#
# Options:
#   --env FILE     load account context from FILE
#   --card CARD_ID override card ID
#
# Environment: CARD_ID, AGE_KEY, VAULT_DIR, PATTERN_VAULT, CARDS_SUBDIR, TOKEN_SEP
#
# COMMAND receives the assembled credential on stdin (one line, newline-terminated).
# COMMAND's stdout passes through to the caller — never the credential.
#
# Safe debug patterns (credential is never printed):
#   with-credential.sh -- wc -c           # byte count only; verifies assembly works
#   with-credential.sh -- cat /dev/null   # discards output; exits 0 if assembly succeeds
#
# To debug a failing consumer, test it with dummy input instead:
#   printf 'dummy\n' | headless-login.sh   # test consumer independently, no real credential

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

OPTS=()
COMMAND=()
found_sep=false
for arg in "$@"; do
  if [[ "$found_sep" == true ]]; then
    COMMAND+=("$arg")
  elif [[ "$arg" == "--" ]]; then
    found_sep=true
  else
    OPTS+=("$arg")
  fi
done

if [[ ${#COMMAND[@]} -eq 0 ]]; then
  cat >&2 <<'USAGE'
error: consumer COMMAND required — this script never prints the credential to stdout.

  Usage: with-credential.sh [OPTIONS] -- COMMAND [ARGS...]

  The credential is assembled and sent to COMMAND's stdin (one line, newline-terminated).
  COMMAND's stdout passes through to the caller.

  Safe ways to verify assembly without exposing the credential:
    with-credential.sh -- wc -c                    # prints byte count
    with-credential.sh -- bash -c 'cat >/dev/null' # verifies vault readable, discards output

  To debug a failing consumer, test it with dummy input — not the real credential:
    printf 'dummy\n' | github-headless-login.sh

  assemble-password.sh is an internal script. Do not call it directly.
USAGE
  exit 2
fi

# Unlock the internal assembler and pipe its output (plus newline) to COMMAND.
# The credential exists only in the anonymous pipe buffer between the two processes.
export _WITH_CREDENTIAL_ACTIVE=1
{ bash "$SCRIPT_DIR/assemble-password.sh" "${OPTS[@]}"; printf '\n'; } | "${COMMAND[@]}"
