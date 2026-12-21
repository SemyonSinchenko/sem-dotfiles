#!/usr/bin/env bash
# Regenerate jars.tsv: the classpath of Metals v2, one jar per line,
# "URL<TAB>sha256" in coursier's resolution order.  Every jar is checked
# against the .sha1 that Maven Central publishes next to it.
#   sem/packages/lock/metals-v2/update.sh 2.0.0-RC1
# Needs coursier (`cs`, or $CS) and curl; writes only jars.tsv.
set -euo pipefail
version=${1:?usage: update.sh VERSION}
cs=${CS:-cs}
here=$(cd "$(dirname "$0")" && pwd)
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
COURSIER_CACHE=$cache "$cs" fetch -q "org.scalameta:metals_2.13:$version" > "$cache/files"
{
  printf '# org.scalameta:metals_2.13:%s (sem/packages/lock/metals-v2/update.sh)\n' "$version"
  while read -r f; do
    url="https://${f#"$cache"/https/}"
    sha1=$(curl -fsSL "$url.sha1" | cut -c1-40)
    [ "$(sha1sum "$f" | cut -c1-40)" = "$sha1" ] || { echo "sha1 mismatch: $url" >&2; exit 1; }
    printf '%s\t%s\n' "$url" "$(sha256sum "$f" | cut -c1-64)"
  done < "$cache/files"
} > "$here/jars.tsv.new"
mv "$here/jars.tsv.new" "$here/jars.tsv"
echo "$(grep -vc '^#' "$here/jars.tsv") jars"
