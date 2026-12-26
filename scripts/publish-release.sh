#!/usr/bin/env bash
# Build locally, create/push the version tag and publish the GitHub Release.
# Uses GitHub API only (no GitHub Actions minutes).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Working tree is not clean; commit your changes before publishing." >&2
  exit 1
fi

bash "$ROOT/scripts/local_ci.sh"

VERSION="$(python3 - <<'PY'
import re
s=open('AudioOrbit.xcodeproj/project.pbxproj').read()
m=re.search(r'MARKETING_VERSION = ([^;]+);', s)
print(m.group(1))
PY
)"
TAG="v$VERSION"
REPO="${AUDIOORBIT_REPO:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"

NOTES="$ROOT/build/release-notes-$TAG.md"
python3 - "$VERSION" "$NOTES" <<'PY'
import re, sys
version, out = sys.argv[1], sys.argv[2]
text = open('CHANGELOG.md').read()
m = re.search(rf'^## {re.escape(version)}.*?(?=^## |\Z)', text, re.M | re.S)
body = m.group(0).strip() if m else f'## {version}'
sha = open('build/AudioOrbit-macOS.zip.sha256').read().strip()
open(out, 'w').write(f'# AudioOrbit {version}\n\n{body}\n\nLocal CI build. SHA-256:\n\n```\n{sha}\n```\n')
PY

if ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  git tag -a "$TAG" -m "AudioOrbit $VERSION"
fi
SKIP_LOCAL_CI=1 git push origin HEAD
SKIP_LOCAL_CI=1 git push origin "refs/tags/$TAG"

if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
  gh release edit "$TAG" --repo "$REPO" --title "AudioOrbit $VERSION" --notes-file "$NOTES"
  gh release upload "$TAG" --repo "$REPO" \
    build/AudioOrbit-macOS.zip build/AudioOrbit-macOS.zip.sha256 --clobber
else
  gh release create "$TAG" --repo "$REPO" \
    build/AudioOrbit-macOS.zip build/AudioOrbit-macOS.zip.sha256 \
    --verify-tag --title "AudioOrbit $VERSION" --notes-file "$NOTES"
fi
echo "Published $TAG: https://github.com/$REPO/releases/tag/$TAG"
