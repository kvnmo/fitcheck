#!/bin/sh
# Xcode Cloud runs this after cloning the repo.
#
# For a build started by a version tag (v1.2 or v1.2.3), set the app's
# version to match the tag, so the tag is the only place a release version is
# written. Other builds keep the version in the project file.
set -eu

PROJECT_FILE="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}/fitcheck.xcodeproj/project.xcproj"
TAG="${CI_TAG:-}"

if [ -z "$TAG" ]; then
  echo "No tag for this build; keeping the project's version."
  exit 0
fi

case "$TAG" in
  v*) ;;
  *)
    echo "Tag '$TAG' is not a version tag; keeping the project's version."
    exit 0
    ;;
esac

VERSION="${TAG#v}"
if ! printf '%s' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+(\.[0-9]+)?$'; then
  echo "error: tag '$TAG' is not a version like v1.2 or v1.2.3" >&2
  exit 1
fi

if ! grep -q '"MARKETING_VERSION": "[^"]*"' "$PROJECT_FILE"; then
  echo "error: no MARKETING_VERSION found in $PROJECT_FILE" >&2
  exit 1
fi

sed -i '' -E "s/(\"MARKETING_VERSION\": \")[^\"]*(\")/\1$VERSION\2/" "$PROJECT_FILE"
echo "Set the app version to $VERSION from tag $TAG."
