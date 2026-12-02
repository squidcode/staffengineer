# shellcheck shell=bash
# License key storage for the squid skills. Sourced by squidup/update.sh and
# squidupgrade/upgrade.sh; not run on its own.
#   macOS Keychain when `security` is there and works (encrypted, survives reinstalls)
#   otherwise a private file: ~/.config/staffengineer/license, mode 600
# Only license_read prints the key (on stdout, for $(...) capture). Nothing here logs it, and
# it is never passed to a command as an argument (the process list shows arguments).
SQUID_KEY_SVC="squidskills-license"
SQUID_LICENSE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/staffengineer/license"

_squid_user() { printf '%s' "${USER:-$(id -un)}"; }
_squid_keychain() { command -v security >/dev/null 2>&1; }
# _squid_q <text> → the text with \ and " escaped, for a "quoted" argument of `security -i`
_squid_q() { printf '%s' "$1" | sed 's/[\\"]/\\&/g'; }

# license_read → the stored key on stdout (nothing when none is stored).
# The file is only there when it holds the newest key (a Keychain save removes it), so it wins.
# Returns 1, with the reason on stderr, when the Keychain could not be read: that is not the
# same as "no key stored", and a caller that took it for that would treat a licensed install
# as a free one. `security` exits 44 (errSecItemNotFound) when there is no such item; anything
# else is a failure, e.g. 36 when the Keychain is locked and the session cannot ask for it.
license_read() {
  local key="" rc=0
  if [ -f "$SQUID_LICENSE_FILE" ]; then
    key="$(head -n 1 "$SQUID_LICENSE_FILE" 2>/dev/null || true)"
  fi
  if [ -z "$key" ] && _squid_keychain; then
    key="$(security find-generic-password -a "$(_squid_user)" -s "$SQUID_KEY_SVC" -w 2>/dev/null)" || rc=$?
    if [ "$rc" != 0 ] && [ "$rc" != 44 ]; then
      cat >&2 <<EOF
✗ The saved license key could not be read from the macOS Keychain (\`security\` exited $rc).
  Nothing was changed. Unlock the Keychain and run this again (in a remote session:
  security unlock-keychain), or pass the key for this run: SQUID_LICENSE_KEY=<license-key>
EOF
      return 1
    fi
  fi
  printf '%s' "$key"
}

# license_save <key> → stores it and prints where it went. Returns 1 if it could not be stored.
# The key reaches `security` on stdin: with -i it reads its command line there (see security(1)),
# so the key is in no process's arguments. A key with whitespace or control characters cannot
# be written on that one line and goes to the private file instead.
license_save() {
  local plain=1
  case "$1" in *[[:space:]]*|*[[:cntrl:]]*) plain="" ;; esac
  if [ -n "$plain" ] && _squid_keychain &&
     printf 'add-generic-password -a "%s" -s "%s" -w "%s" -U -T /usr/bin/security\n' \
       "$(_squid_q "$(_squid_user)")" "$SQUID_KEY_SVC" "$(_squid_q "$1")" | security -i >/dev/null 2>&1; then
    rm -f "$SQUID_LICENSE_FILE"
    printf '%s\n' "the macOS Keychain"
    return 0
  fi
  # No Keychain here, or it refused (locked, headless session): use the private file.
  ( umask 077
    mkdir -p "$(dirname "$SQUID_LICENSE_FILE")" &&
    printf '%s\n' "$1" > "$SQUID_LICENSE_FILE" &&
    chmod 600 "$SQUID_LICENSE_FILE" ) 2>/dev/null || return 1
  printf '%s\n' "$SQUID_LICENSE_FILE (readable only by you)"
}

# license_forget → removes the key from both places
license_forget() {
  if _squid_keychain; then
    security delete-generic-password -a "$(_squid_user)" -s "$SQUID_KEY_SVC" >/dev/null 2>&1 || true
  fi
  rm -f "$SQUID_LICENSE_FILE"
}
