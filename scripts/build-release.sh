#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
project_root="${script_dir:h}"
derived_data="${AUDIOORBIT_DERIVED_DATA:-${project_root}/build/DerivedData}"
output_directory="${AUDIOORBIT_OUTPUT_DIRECTORY:-${project_root}/build}"
version="${AUDIOORBIT_VERSION:-0.6.0}"
build_number="${AUDIOORBIT_BUILD_NUMBER:-30}"

mkdir -p "${output_directory}"

xcodebuild build \
  -project "${project_root}/AudioOrbit.xcodeproj" \
  -scheme AudioOrbit \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "${derived_data}" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  DEVELOPMENT_TEAM="" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  OTHER_CODE_SIGN_FLAGS="" \
  MARKETING_VERSION="${version}" \
  CURRENT_PROJECT_VERSION="${build_number}"

app_path="${derived_data}/Build/Products/Release/AudioOrbit.app"
package_path="${output_directory}/AudioOrbit-macOS.zip"

codesign --verify --deep --strict --verbose=2 "${app_path}"
ditto -c -k --keepParent "${app_path}" "${package_path}"
shasum -a 256 "${package_path}" > "${package_path}.sha256"

print "Created ${package_path} and ${package_path}.sha256 (ad-hoc signed, unsigned/notarization-free community build)"
