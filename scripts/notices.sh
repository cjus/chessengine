#!/usr/bin/env bash
# Writes the third-party notices that go with each release of cb2026, into
# target/licences/THIRD-PARTY-NOTICES.txt.
#
#   scripts/notices.sh                the release binaries: Syzygy included, GPL-3.0-or-later
#   NO_SYZYGY=1 scripts/notices.sh    a cb2026 built with --no-default-features (no Syzygy),
#                                     MIT OR Apache-2.0 throughout: for a package whose terms
#                                     don't allow GPL code, such as an app store's
#
# The licences of the crates cb2026 is built with ask that their notices go with every copy of
# the program: the MIT and BSD licences' copyright lines, Apache-2.0's NOTICE files. This gathers
# them with cargo-about (scripts/notices/about.toml and the template scripts/notices/notices.hbs),
# which reads each crate's own licence files, and adds any crate's NOTICE file (none today),
# found through a second template, scripts/notices/crates.hbs, which lists the crates' folders.
# The opening paragraph, which says what the program is licensed under as a whole, is written
# here, since it depends on the build. The release workflow runs it once, on Linux, and puts
# the file in every package.
#
# With NO_SYZYGY=1 cargo-about reads only the cb2026 program's crate (crates/cli) without its
# default features, so shakmaty and shakmaty-syzygy aren't listed, and the script fails if any
# GPL licence is: a notice that names a licence the program doesn't carry contradicts it.
#
# Needs cargo-about 0.9 (cargo install --locked cargo-about@0.9.2 --features cli) and the
# network: it fetches, from a crate's repository, the licence files the crate didn't package.
set -euo pipefail

if [[ $# -gt 0 ]]; then
  sed -n '2,24p' "$0"
  exit 2
fi
cd "$(dirname "$0")/.."
if ! cargo about --version >/dev/null 2>&1; then
  echo "cargo-about isn't installed: cargo install --locked cargo-about@0.9.2 --features cli" >&2
  exit 1
fi

OUT="${CARGO_TARGET_DIR:-target}/licences"
NOTICES="$OUT/THIRD-PARTY-NOTICES.txt"
CRATES=$(mktemp)
FOLDERS=$(mktemp)
trap 'rm -f "$CRATES" "$FOLDERS"' EXIT
mkdir -p "$OUT"

if [[ "${NO_SYZYGY:-}" == 1 ]]; then
  SCOPE=(-m crates/cli/Cargo.toml --no-default-features)
  WHOLE="Built without Syzygy tablebase probing (--no-default-features), as this copy is, it links
no GPL code, so the program is under the MIT licence or the Apache License 2.0 throughout. Its
source is at https://github.com/cjus/chessengine."
else
  SCOPE=()
  WHOLE="Built with Syzygy tablebase probing, as the release binaries are, it links shakmaty and
shakmaty-syzygy (GPL-3.0-or-later), so that program as a whole is under the GNU General Public
License 3.0 or later (LICENSE-GPL-3.0). Its source is at https://github.com/cjus/chessengine."
fi

# `${SCOPE[@]+...}`: macOS's bash 3.2 calls an empty array unbound under `set -u`, which stopped
# the direct (Syzygy) build's notices there with "SCOPE[@]: unbound variable".
cargo about generate --locked ${SCOPE[@]+"${SCOPE[@]}"} -c scripts/notices/about.toml -o "$CRATES" scripts/notices/notices.hbs
cargo about generate --locked ${SCOPE[@]+"${SCOPE[@]}"} -c scripts/notices/about.toml -o "$FOLDERS" scripts/notices/crates.hbs

RULE="--------------------------------------------------------------------------------"
{
  cat <<HEADER
Third-party notices for cb2026
==============================

cb2026 is Copyright (c) 2026 Carlos Justiniano, under the MIT licence or the Apache License 2.0,
at your choice (LICENSE-MIT, LICENSE-APACHE).
$WHOLE
The Chess Node Protocol's crate, cnp, is by the same author, under the same two licences.

HEADER
  cat "$CRATES"
  shopt -s nullglob nocaseglob
  while read -r manifest; do
    [[ -n "$manifest" ]] || continue
    folder=$(dirname "$manifest")
    for notice in "$folder"/NOTICE*; do
      printf '\n%s\nThe NOTICE file of %s\n\n' "$RULE" "$(basename "$folder")"
      cat "$notice"
    done
  done < "$FOLDERS"
} > "$NOTICES"

if [[ "${NO_SYZYGY:-}" == 1 ]] && grep -qE 'GNU (Lesser |Affero )?General Public License|shakmaty' "$NOTICES"; then
  echo "NO_SYZYGY=1, but the notices name a GPL licence or shakmaty: $NOTICES" >&2
  exit 1
fi
echo "Wrote $NOTICES"
