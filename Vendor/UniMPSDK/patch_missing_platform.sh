#!/bin/zsh
# Patch UniMP static archives whose .o files lack LC_BUILD_VERSION /
# LC_VERSION_MIN_*, which triggers hundreds of
# "No platform load command found" linker warnings on modern Xcode.
#
# Keeps only arm64 (device) and x86_64 (simulator) slices for patched
# archives, matching EXCLUDED_ARCHS[sdk=iphonesimulator*]=arm64.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

IOS_MIN="13.0"
IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-version 2>/dev/null | cut -d. -f1,2)"
SIM_SDK="$(xcrun --sdk iphonesimulator --show-sdk-version 2>/dev/null | cut -d. -f1,2)"
IOS_SDK="${IOS_SDK:-18.0}"
SIM_SDK="${SIM_SDK:-18.0}"

IPHONEOS_SDKROOT="$(xcrun --sdk iphoneos --show-sdk-path)"
IPHONESIM_SDKROOT="$(xcrun --sdk iphonesimulator --show-sdk-path)"

needs_platform() {
  local obj="$1"
  local out
  out="$(otool -l "$obj" 2>/dev/null || true)"
  if print -r -- "$out" | /usr/bin/grep -q "LC_BUILD_VERSION\|LC_VERSION_MIN"; then
    return 1
  fi
  return 0
}

archive_has_missing_platform() {
  local lib="$1"
  local tmp thin info archs arch od
  tmp="$(mktemp -d)"
  info="$(lipo -info "$lib")"
  if print -r -- "$info" | /usr/bin/grep -q "Non-fat"; then
    archs=("${info##* }")
  else
    archs=(${(s: :)${info##*: }})
  fi
  for arch in arm64 x86_64; do
    if ! print -r -- " ${archs[@]} " | /usr/bin/grep -q " $arch "; then
      continue
    fi
    thin="$tmp/${arch}.a"
    if (( ${#archs[@]} == 1 )) && [[ "${archs[1]}" == "$arch" ]]; then
      cp -f "$lib" "$thin"
    else
      lipo "$lib" -thin "$arch" -output "$thin" 2>/dev/null || continue
    fi
    od="$tmp/o_$arch"
    mkdir -p "$od"
    (cd "$od" && ar -x "$thin")
    local member
    for member in "$od"/*.o(N); do
      if needs_platform "$member"; then
        rm -rf "$tmp"
        return 0
      fi
    done
  done
  rm -rf "$tmp"
  return 1
}

patch_object() {
  local src="$1"
  local arch="$2"
  local dst="$3"
  local platform syslibroot sdk
  case "$arch" in
    arm64)
      platform="ios"
      syslibroot="$IPHONEOS_SDKROOT"
      sdk="$IOS_SDK"
      ;;
    x86_64)
      platform="ios-simulator"
      syslibroot="$IPHONESIM_SDKROOT"
      sdk="$SIM_SDK"
      ;;
    *)
      print -u2 "unsupported arch: $arch"
      return 1
      ;;
  esac
  # ld -r rewrites the object and injects LC_BUILD_VERSION (vtool often
  # fails here with "not enough space to hold load commands").
  # Swallow the expected "no platform load command found" on the input .o.
  if ! xcrun ld -r -arch "$arch" -syslibroot "$syslibroot" \
      -platform_version "$platform" "$IOS_MIN" "$sdk" \
      -o "$dst" "$src" 2>/dev/null; then
    return 1
  fi
  [[ -f "$dst" ]] || return 1
  otool -l "$dst" | /usr/bin/grep -q "LC_BUILD_VERSION"
}

patch_archive() {
  local lib="$1"
  [[ -f "$lib" ]] || return 0

  if ! archive_has_missing_platform "$lib"; then
    print "ok: $(basename "$lib")"
    return 0
  fi

  local tmp thin_dir patched_archs=()
  tmp="$(mktemp -d)"
  thin_dir="$tmp/thin"
  mkdir -p "$thin_dir"

  local info archs
  info="$(lipo -info "$lib")"
  if print -r -- "$info" | /usr/bin/grep -q "Non-fat"; then
    archs=("${info##* }")
  else
    archs=(${(s: :)${info##*: }})
  fi

  local arch thin objs_dir member base patched
  for arch in arm64 x86_64; do
    if ! print -r -- " ${archs[@]} " | /usr/bin/grep -q " $arch "; then
      continue
    fi
    thin="$thin_dir/${arch}.a"
    if (( ${#archs[@]} == 1 )) && [[ "${archs[1]}" == "$arch" ]]; then
      cp -f "$lib" "$thin"
    else
      lipo "$lib" -thin "$arch" -output "$thin"
    fi

    objs_dir="$tmp/o_$arch"
    mkdir -p "$objs_dir"
    (cd "$objs_dir" && ar -x "$thin")

    for member in "$objs_dir"/*.o(N); do
      base="$(basename "$member")"
      if needs_platform "$member"; then
        patched="$objs_dir/_patched_$base"
        if patch_object "$member" "$arch" "$patched"; then
          mv -f "$patched" "$member"
        else
          print -u2 "error: failed to patch $base ($arch) in $(basename "$lib")"
          rm -rf "$tmp"
          return 1
        fi
      fi
    done

    rm -f "$thin"
    (cd "$objs_dir" && ar rcs "$thin" *.o)
    patched_archs+=("$thin")
  done

  if (( ${#patched_archs[@]} == 0 )); then
    print -u2 "error: no arm64/x86_64 slice in $lib"
    rm -rf "$tmp"
    return 1
  fi

  if (( ${#patched_archs[@]} == 1 )); then
    cp -f "${patched_archs[1]}" "$lib"
  else
    lipo -create "${patched_archs[@]}" -output "$lib"
  fi
  print "patched: $lib"
  rm -rf "$tmp"
}

print "Patching UniMP archives under $ROOT ..."
print "ios sdk=$IOS_SDK  sim sdk=$SIM_SDK  minos=$IOS_MIN"

for lib in "$ROOT"/**/Libs/*.a(N); do
  patch_archive "$lib"
done

print "Done."
