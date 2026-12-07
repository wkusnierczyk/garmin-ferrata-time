#!/usr/bin/env bash
# The phone app's version from a release tag (#242): versionName is the tag without its v, and
# versionCode is major * 10000 + minor * 100 + patch, so v0.3.0 gives 300 and v1.2.3 gives 10203.
# Google Play takes a bundle only with a versionCode higher than any before it; this one rises with
# the version and needs no counter, so releases go out in version order only. Minor and patch stay
# below 100; a tag that is not v<major>.<minor>.<patch>, or breaks that, is refused.
#
# Usage: android-version.sh <tag>   prints name=<versionName> and code=<versionCode>, one per line,
# in the form $GITHUB_OUTPUT takes. The release workflow runs it in both of its phone app jobs, so
# the code the bundle is built with and the one Play is checked against are worked out once.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <tag>" >&2
  exit 2
fi
tag=$1
if ! [[ $tag =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "::error::$tag is not v<major>.<minor>.<patch>, so it gives the phone app no version" >&2
  exit 1
fi
# 10# keeps a part such as 08 decimal.
major=$((10#${BASH_REMATCH[1]})) minor=$((10#${BASH_REMATCH[2]})) patch=$((10#${BASH_REMATCH[3]}))
if [ "$minor" -gt 99 ] || [ "$patch" -gt 99 ]; then
  echo "::error::$tag: the phone app's versionCode takes a minor and a patch below 100" >&2
  exit 1
fi
echo "name=$major.$minor.$patch"
echo "code=$((major * 10000 + minor * 100 + patch))"
