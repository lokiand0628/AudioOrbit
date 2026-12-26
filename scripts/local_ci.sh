#!/usr/bin/env bash
# Local validation, test and release build for AudioOrbit.
# Runs offline on this Mac. Uses full Xcode when installed, otherwise falls
# back to the Command Line Tools toolchain (swiftc + clang + XCTest shim).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODE="all"
INSTALL=0
for arg in "$@"; do
  case "$arg" in
    "" ) ;;
    --tests-only) MODE="tests" ;;
    --build-only) MODE="build" ;;
    --install) INSTALL=1 ;;
    -h|--help)
      cat <<'EOF'
Usage: bash scripts/local_ci.sh [--tests-only|--build-only] [--install]

  (default)        Run all local checks: secret scan, Python tests, Swift unit
                   tests, Release build, bundle verification and ZIP packaging.
  --tests-only     Run tests only (no app build/package).
  --build-only     Build + package the Release app only (skip tests).
  --install        Also replace /Applications/AudioOrbit.app and relaunch it.

Environment:
  SKIP_LOCAL_CI=1  Make .githooks/pre-push skip the checks.
EOF
      exit 0
      ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

section() { printf '\n==> %s\n' "$1"; }

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/audioorbit-local-ci.XXXXXX")"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.2"
BUNDLE_ID="me.snowzjx.AudioOrbit"
REQUIREMENT='=designated => identifier "me.snowzjx.AudioOrbit" and info[AudioOrbitLocalDevelopmentIdentity] = "4C4776C5-86E0-4CB7-94DA-EAA234293C3D"'

HAS_XCODE=0
if xcodebuild -version >/dev/null 2>&1; then
  HAS_XCODE=1
fi

VERSION="$(python3 - <<'PY'
import re
s=open('AudioOrbit.xcodeproj/project.pbxproj').read()
m=re.search(r'MARKETING_VERSION = ([^;]+);', s)
print(m.group(1) if m else '0.0.0')
PY
)"
BUILD_NUMBER="$(python3 - <<'PY'
import re
s=open('AudioOrbit.xcodeproj/project.pbxproj').read()
m=re.search(r'CURRENT_PROJECT_VERSION = ([^;]+);', s)
print(m.group(1) if m else '0')
PY
)"

run_gitleaks() {
  section "Secret scan (gitleaks)"
  if command -v gitleaks >/dev/null 2>&1; then
    gitleaks git --redact --log-opts="--branches --tags" "$ROOT" || {
      echo "gitleaks reported findings" >&2
      exit 1
    }
  else
    echo "WARNING: gitleaks is not installed; skipping secret scan." >&2
  fi
}

run_python_tests() {
  section "Python E2E framework tests"
  python3 -m unittest discover -s tools/e2e/tests -v
}

write_xctest_shim() {
  cat > "$TMP_DIR/XCTestShim.swift" <<'SWIFT'
import Foundation

public final class XCTestReport {
    public static var failures: [String] = []
    public static var passed = 0
    public static var failed = 0

    public static func fail(_ message: String, file: StaticString = #filePath, line: UInt = #line) {
        let text = "\(file):\(line): \(message)"
        failures.append(text)
        print("FAIL \(text)")
    }

    public static func finish() -> Never {
        if failures.isEmpty {
            print("Executed \(passed) tests, with 0 failures")
            exit(0)
        }
        print("Executed \(passed + failed) tests, with \(failures.count) failures")
        exit(1)
    }
}

open class XCTestCase: NSObject {
    private var teardownBlocks: [() throws -> Void] = []

    public override init() { super.init() }

    public func addTeardownBlock(_ block: @escaping () throws -> Void) {
        teardownBlocks.append(block)
    }

    public func runTeardowns() {
        let blocks = teardownBlocks
        teardownBlocks = []
        for block in blocks.reversed() {
            do { try block() } catch { XCTestReport.fail("teardown threw \(error)") }
        }
    }
}

private func evaluate<T>(_ expression: () throws -> T) -> T? {
    do { return try expression() } catch {
        XCTestReport.fail("threw error: \(error)")
        return nil
    }
}

public func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let value = evaluate(expression) else { return }
    if !value { XCTestReport.fail(message().isEmpty ? "XCTAssertTrue failed" : message(), file: file, line: line) }
}

public func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let value = evaluate(expression) else { return }
    if value { XCTestReport.fail(message().isEmpty ? "XCTAssertFalse failed" : message(), file: file, line: line) }
}

public func XCTAssertEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if lhs != rhs {
        XCTestReport.fail("XCTAssertEqual failed: (\(lhs)) is not equal to (\(rhs))\(message().isEmpty ? "" : " - " + message())", file: file, line: line)
    }
}

public func XCTAssertEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T?, _ expression2: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = try? expression1(), let rhs = try? expression2() else {
        if (try? expression1()) == nil && (try? expression2()) == nil { return }
        XCTestReport.fail("XCTAssertEqual failed: one value is nil", file: file, line: line)
        return
    }
    if lhs != rhs {
        XCTestReport.fail("XCTAssertEqual failed: (\(lhs)) is not equal to (\(rhs))\(message().isEmpty ? "" : " - " + message())", file: file, line: line)
    }
}

public func XCTAssertEqual(_ expression1: @autoclosure () throws -> Double, _ expression2: @autoclosure () throws -> Double, accuracy: Double, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if abs(lhs - rhs) > accuracy {
        XCTestReport.fail("XCTAssertEqual failed: (\(lhs)) is not equal to (\(rhs)) +/- \(accuracy)\(message().isEmpty ? "" : " - " + message())", file: file, line: line)
    }
}

public func XCTAssertEqual(_ expression1: @autoclosure () throws -> Float, _ expression2: @autoclosure () throws -> Float, accuracy: Float, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if abs(lhs - rhs) > accuracy {
        XCTestReport.fail("XCTAssertEqual failed: (\(lhs)) is not equal to (\(rhs)) +/- \(accuracy)\(message().isEmpty ? "" : " - " + message())", file: file, line: line)
    }
}

public func XCTAssertNotEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if lhs == rhs { XCTestReport.fail("XCTAssertNotEqual failed: (\(lhs)) is equal to (\(rhs))", file: file, line: line) }
}

public func XCTAssertGreaterThan<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if !(lhs > rhs) { XCTestReport.fail("XCTAssertGreaterThan failed: (\(lhs)) is not greater than (\(rhs))", file: file, line: line) }
}

public func XCTAssertLessThan<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let lhs = evaluate(expression1), let rhs = evaluate(expression2) else { return }
    if !(lhs < rhs) { XCTestReport.fail("XCTAssertLessThan failed: (\(lhs)) is not less than (\(rhs))", file: file, line: line) }
}

public func XCTAssertNil<T>(_ expression: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let value = evaluate(expression) else { return }
    if let value { XCTestReport.fail("XCTAssertNil failed: (\(value)) is not nil", file: file, line: line) }
}

public func XCTAssertNotNil<T>(_ expression: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    guard let value = evaluate(expression) else { return }
    if value == nil { XCTestReport.fail("XCTAssertNotNil failed", file: file, line: line) }
}

public func XCTUnwrap<T>(_ expression: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) throws -> T {
    if let value = try expression() { return value }
    XCTestReport.fail(message().isEmpty ? "XCTUnwrap failed: value is nil" : message(), file: file, line: line)
    throw NSError(domain: "XCTestShim", code: 1)
}
SWIFT
}

generate_test_runner() {
  python3 - "$1" <<'PY'
import re, glob, sys
out = sys.argv[1]
classes = []
for fn in sorted(glob.glob('AudioOrbitTests/*.swift')):
    s = open(fn).read()
    for cm in re.finditer(r'(?:final )?class (\w+): XCTestCase \{(.*?)(?=\n\}\n|\Z)', s, re.S):
        cls, body = cm.group(1), cm.group(2)
        methods = []
        for line in body.splitlines():
            m = re.match(r'\s*func (test\w+)\(\)([^{]*)\{', line)
            if m:
                methods.append((m.group(1), 'async' in m.group(2)))
        if methods:
            classes.append((cls, methods))
with open(out, 'w') as f:
    f.write('import XCTest\n\n@main\nstruct LocalTestRunner {\n    static func main() async {\n        let cases: [(String, () async throws -> Void)] = [\n')
    for cls, methods in classes:
        for m, is_async in methods:
            if is_async:
                call = f'let c = {cls}(); defer {{ c.runTeardowns() }}; try await c.{m}()'
            else:
                call = f'let c = {cls}(); defer {{ c.runTeardowns() }}; try c.{m}()'
            f.write(f'            ("{cls}.{m}", {{ {call} }}),\n')
    f.write('        ]\n')
    f.write('''        for (name, body) in cases {
            let before = XCTestReport.failures.count
            do { try await body() } catch { XCTestReport.fail("threw \\(error)") }
            if XCTestReport.failures.count == before {
                XCTestReport.passed += 1
                print("ok \\(name)")
            } else {
                XCTestReport.failed += 1
            }
        }
        XCTestReport.finish()
    }
}
''')
print(f'Generated {sum(len(m) for _, m in classes)} test cases from {len(classes)} classes')
PY
}

compile_bridge_object() {
  clang -c "$ROOT/AudioOrbit/Realtime/AudioBridge.c" \
    -o "$TMP_DIR/AudioBridge.o" \
    -I "$ROOT/AudioOrbit/Realtime" \
    -isysroot "$SDK_PATH" -mmacosx-version-min=14.2 -arch "$ARCH" -O2
}

run_clt_tests() {
  section "Swift unit tests (Command Line Tools + XCTest shim)"
  write_xctest_shim
  swiftc -sdk "$SDK_PATH" -target "$TARGET" \
    -emit-module -emit-library -module-name XCTest \
    "$TMP_DIR/XCTestShim.swift" \
    -emit-module-path "$TMP_DIR/XCTest.swiftmodule" \
    -o "$TMP_DIR/libXCTest.dylib"
  compile_bridge_object
  swiftc -sdk "$SDK_PATH" -target "$TARGET" -O \
    -enable-testing -emit-module -emit-library -module-name AudioOrbit \
    -I "$ROOT/AudioOrbit/Realtime" \
    -import-objc-header "$ROOT/AudioOrbit/Realtime/AudioOrbit-Bridging-Header.h" \
    -emit-module-path "$TMP_DIR/AudioOrbit.swiftmodule" \
    $(find "$ROOT/AudioOrbit" -name '*.swift' ! -path '*/UI/*' ! -name 'AudioOrbitApp.swift' | sort) \
    "$TMP_DIR/AudioBridge.o" -o "$TMP_DIR/libAudioOrbit.dylib"
  generate_test_runner "$TMP_DIR/TestMain.swift"
  swiftc -sdk "$SDK_PATH" -target "$TARGET" \
    -I "$TMP_DIR" -L "$TMP_DIR" -lAudioOrbit -lXCTest \
    -Xlinker -rpath -Xlinker "$TMP_DIR" \
    AudioOrbitTests/*.swift "$TMP_DIR/TestMain.swift" \
    -o "$TMP_DIR/AudioOrbitTests" 2>"$TMP_DIR/test-compile.log" || {
      cat "$TMP_DIR/test-compile.log" >&2
      exit 1
    }
  "$TMP_DIR/AudioOrbitTests"
}

run_xcode_tests() {
  section "Swift unit tests (xcodebuild)"
  local test_plist="$TMP_DIR/AudioOrbit-TestHost-Info.plist"
  cp Config/Info.plist "$test_plist"
  plutil -replace LSMultipleInstancesProhibited -bool NO "$test_plist"
  xcodebuild \
    -project AudioOrbit.xcodeproj \
    -scheme AudioOrbit \
    -configuration Debug \
    -destination 'platform=macOS' \
    -derivedDataPath "$ROOT/build/DerivedData" \
    INFOPLIST_FILE="$test_plist" \
    test
}

run_swift_tests() {
  if [[ "$HAS_XCODE" == "1" ]]; then
    run_xcode_tests
  else
    run_clt_tests
  fi
}

write_local_info_plist() {
  local app="$1"
  python3 - "$app/Contents/Info.plist" "$VERSION" "$BUILD_NUMBER" <<'PY'
import plistlib, sys, re
out, version, build = sys.argv[1], sys.argv[2], sys.argv[3]
data = plistlib.load(open('Config/Info.plist', 'rb'))
substitutions = {
    '$(DEVELOPMENT_LANGUAGE)': 'en',
    '$(EXECUTABLE_NAME)': 'AudioOrbit',
    '$(PRODUCT_NAME)': 'AudioOrbit',
    '$(PRODUCT_BUNDLE_IDENTIFIER)': 'me.snowzjx.AudioOrbit',
    '$(PRODUCT_BUNDLE_PACKAGE_TYPE)': 'APPL',
    '$(MARKETING_VERSION)': version,
    '$(CURRENT_PROJECT_VERSION)': build,
    '$(MACOSX_DEPLOYMENT_TARGET)': '14.2',
}
def walk(v):
    if isinstance(v, str):
        for k, val in substitutions.items():
            v = v.replace(k, val)
        return v
    if isinstance(v, list): return [walk(x) for x in v]
    if isinstance(v, dict): return {k: walk(x) for k, x in v.items()}
    return v
data = walk(data)
data['CFBundleIconFile'] = 'AppIcon'
data['CFBundleIconName'] = 'AppIcon'
with open(out, 'wb') as f:
    plistlib.dump(data, f)
PY
}

compile_localizations() {
  local app="$1"
  python3 - "$app/Contents/Resources" <<'PY'
import json, os, sys
resources = sys.argv[1]
def esc(s):
    return s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')
def emit(catalog_path, out_path):
    data = json.load(open(catalog_path))
    lines = []
    for key, entry in sorted(data.get('strings', {}).items()):
        value = entry.get('localizations', {}).get('zh-Hans', {}).get('stringUnit', {}).get('value')
        if value:
            lines.append(f'"{esc(key)}" = "{esc(value)}";')
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')
emit('AudioOrbit/Localizable.xcstrings', os.path.join(resources, 'zh-Hans.lproj', 'Localizable.strings'))
emit('AudioOrbit/InfoPlist.xcstrings', os.path.join(resources, 'zh-Hans.lproj', 'InfoPlist.strings'))
PY
}

build_clt_app() {
  local app="$1"
  section "Release build (Command Line Tools: swiftc + clang)"
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  printf 'APPL????' > "$app/Contents/PkgInfo"

  compile_bridge_object
  swiftc -sdk "$SDK_PATH" -target "$TARGET" -O \
    -I "$ROOT/AudioOrbit/Realtime" \
    -import-objc-header "$ROOT/AudioOrbit/Realtime/AudioOrbit-Bridging-Header.h" \
    $(find "$ROOT/AudioOrbit" -name '*.swift' | sort) \
    "$TMP_DIR/AudioBridge.o" \
    -o "$app/Contents/MacOS/AudioOrbit"

  write_local_info_plist "$app"
  compile_localizations "$app"
  if [[ -f "$ROOT/Config/Resources/AppIcon.icns" ]]; then
    cp "$ROOT/Config/Resources/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
  fi
}

build_xcode_app() {
  local app="$1"
  section "Release build (xcodebuild)"
  xcodebuild build \
    -project AudioOrbit.xcodeproj \
    -scheme AudioOrbit \
    -configuration Release \
    -destination 'platform=macOS' \
    -derivedDataPath "$ROOT/build/DerivedData" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="-" \
    DEVELOPMENT_TEAM="" \
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER"
  local built="$ROOT/build/DerivedData/Build/Products/Release/AudioOrbit.app"
  rm -rf "$app"
  ditto "$built" "$app"
}

verify_and_package() {
  local app="$1"
  section "Verify bundle and package"
  codesign --verify --deep --strict --verbose=2 "$app"
  local requirement
  requirement="$(codesign -d -r- "$app" 2>&1 | tr -d '\n')"
  echo "$requirement"
  if [[ "$requirement" != *'identifier "me.snowzjx.AudioOrbit"'* ]] \
      || [[ "$requirement" != *'AudioOrbitLocalDevelopmentIdentity'* ]]; then
    echo "ERROR: designated requirement is not stable: $requirement" >&2
    exit 1
  fi
  test -f "$app/Contents/Resources/zh-Hans.lproj/Localizable.strings"
  test -f "$app/Contents/Resources/zh-Hans.lproj/InfoPlist.strings"
  /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" | grep -Fx "$VERSION" >/dev/null
  /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" | grep -Fx "$BUNDLE_ID" >/dev/null
  /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist" | grep -Fx "$BUILD_NUMBER" >/dev/null

  rm -f "$ROOT/build/AudioOrbit-macOS.zip" "$ROOT/build/AudioOrbit-macOS.zip.sha256"
  (cd "$ROOT/build" && ditto -c -k --keepParent "AudioOrbit.app" "AudioOrbit-macOS.zip")
  (cd "$ROOT/build" && shasum -a 256 "AudioOrbit-macOS.zip" > "AudioOrbit-macOS.zip.sha256")
  echo "Built: $ROOT/build/AudioOrbit.app"
  echo "Archive: $ROOT/build/AudioOrbit-macOS.zip"
  cat "$ROOT/build/AudioOrbit-macOS.zip.sha256"
}

install_app() {
  local app="$1"
  section "Install /Applications/AudioOrbit.app"
  osascript -e 'tell application "AudioOrbit" to quit' >/dev/null 2>&1 || true
  pkill -x AudioOrbit >/dev/null 2>&1 || true
  sleep 1
  rm -rf /Applications/AudioOrbit.app
  ditto "$app" /Applications/AudioOrbit.app
  open /Applications/AudioOrbit.app
  sleep 2
  pgrep -lf '/Applications/AudioOrbit.app' || true
}

build_app() {
  local app="$ROOT/build/AudioOrbit.app"
  mkdir -p "$ROOT/build"
  if [[ "$HAS_XCODE" == "1" ]]; then
    build_xcode_app "$app"
  else
    build_clt_app "$app"
  fi
  # Normalize ad-hoc signature so the designated requirement stays stable
  # regardless of which toolchain produced the binary.
  codesign --force --deep --sign - --options runtime \
    --identifier "$BUNDLE_ID" \
    --requirements "$REQUIREMENT" \
    "$app"
  verify_and_package "$app"
}

if [[ "$MODE" == "all" || "$MODE" == "tests" ]]; then
  if [[ "${LOCAL_CI_SKIP_GITLEAKS:-0}" == "1" ]]; then
    section "Secret scan (gitleaks) skipped by LOCAL_CI_SKIP_GITLEAKS=1"
  else
    run_gitleaks
  fi
  run_python_tests
  run_swift_tests
fi

if [[ "$MODE" == "all" || "$MODE" == "build" ]]; then
  build_app
  if [[ "$INSTALL" == "1" ]]; then
    install_app "$ROOT/build/AudioOrbit.app"
  fi
fi

section "Local CI passed"
