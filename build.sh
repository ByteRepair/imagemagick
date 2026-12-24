#!/usr/bin/env bash
# Builds ImageMagick's static libraries for one target and packs
# dist/imagemagick-<target>.tar.gz:
#
#   ./build.sh linux-x64
#
# Targets: android-arm64, ios-device-arm64, ios-simulator-arm64, macos-arm64,
# linux-x64, win-x64.
set -euo pipefail

target=${1:?usage: build.sh <target>}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/versions.sh"
work=${WORK:-$here/build}
dist=${DIST:-$here/dist}

api=26       # Entoli's Android minSdk
ios_min=26.0 # Entoli's iOS deployment target
mac_min=15.0 # Entoli's macOS deployment target

jobs=${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

cflags="-O2"
args=()
case $target in
  android-arm64)
    ndk=${ANDROID_NDK_LATEST_HOME:?ANDROID_NDK_LATEST_HOME must point at an NDK}
    tc=$ndk/toolchains/llvm/prebuilt/linux-x86_64
    cc=$tc/bin/aarch64-linux-android$api-clang
    args=(
      --host=aarch64-linux-android
      AR="$tc/bin/llvm-ar"
      RANLIB="$tc/bin/llvm-ranlib"
      STRIP="$tc/bin/llvm-strip"
    )
    ;;
  ios-device-arm64|ios-simulator-arm64)
    sdk=iphoneos
    min=-miphoneos-version-min=$ios_min
    if [ "$target" = ios-simulator-arm64 ]; then
      sdk=iphonesimulator
      min=-mios-simulator-version-min=$ios_min
    fi
    sysroot=$(xcrun --sdk "$sdk" --show-sdk-path)
    cc=$(xcrun --sdk "$sdk" -f clang)
    ldflags="-arch arm64 $min -isysroot $sysroot"
    cflags+=" $ldflags"
    args=(
      --host=aarch64-apple-darwin
      --with-sysroot="$sysroot"
      LDFLAGS="$ldflags"
      # The iOS SDK has getentropy() in libSystem but declares it in no
      # header, so configure finds it and the build fails to compile it.
      ac_cv_func_getentropy=no
    )
    ;;
  macos-arm64)
    cc=clang
    cflags+=" -arch arm64 -mmacosx-version-min=$mac_min"
    ;;
  linux-x64)
    cc=cc
    ;;
  win-x64)
    cc=gcc
    # GDI32 is auto-enabled on Windows and is not needed by the PAM/MIFF path.
    args=( --host=x86_64-w64-mingw32 --without-gdi32 )
    ;;
  *)
    echo "unknown target: $target" >&2
    exit 2
    ;;
esac
args+=( CC="$cc" CFLAGS="$cflags" )

mkdir -p "$work" "$dist"
src=$work/ImageMagick-$IMAGEMAGICK_VERSION
if [ ! -f "$src/configure" ]; then
  tarball=$work/ImageMagick-$IMAGEMAGICK_VERSION.tar.xz
  curl -fsSL --retry 5 --retry-delay 2 -o "$tarball" "$IMAGEMAGICK_URL"
  echo "$IMAGEMAGICK_SHA256  $tarball" | sha256 -c -
  tar -xJf "$tarball" -C "$work"
fi

stage=$work/stage/$target
rm -rf "$stage"

# Static, no loadable modules, no delegates. The shim hands ImageMagick PAM or
# MIFF frames decoded by FFmpeg, so the coders compiled in need no external
# library; every delegate is named here so a runner's installed headers cannot
# turn one on.
common=(
  --prefix="$stage"
  --disable-shared
  --enable-static
  --enable-pic
  --with-modules=no
  --without-magick-plus-plus
  --without-perl
  --without-utilities
  --disable-docs
  --disable-openmp
  --with-quantum-depth=16
  --disable-hdri
  --without-x
  --without-gslib
  --without-autotrace
  --without-bzlib
  --without-zip
  --without-zlib
  --without-zstd
  --without-djvu
  --without-dmr
  --without-dps
  --without-fftw
  --without-flif
  --without-fontconfig
  --without-fpx
  --without-freetype
  --without-gvc
  --without-heic
  --without-jbig
  --without-jpeg
  --without-jxl
  --without-lcms
  --without-lqr
  --without-lzma
  --without-openexr
  --without-openjp2
  --without-pango
  --without-png
  --without-raqm
  --without-raw
  --without-rsvg
  --without-tiff
  --without-uhdr
  --without-webp
  --without-wmf
  --without-xml
)

cd "$src"
# Objects from another target cannot be reused; distclean leaves the tree as
# extracted.
if [ -f Makefile ]; then
  make distclean >/dev/null
fi
cmd=(./configure "${common[@]}" "${args[@]}")
"${cmd[@]}"
delegates=$(grep '^#define .*_DELEGATE 1$' config/config.h || true)
if [ -n "$delegates" ]; then
  echo "a delegate was enabled despite the --without flags; refusing to build:" >&2
  printf '%s\n' "$delegates" >&2
  exit 1
fi
make -j"$jobs"
make install

# --prefix is the staging directory, so the installed .la files, pkg-config
# files and *-config scripts all name a path nothing else has; drop them. The
# runtime config directory is set through MAGICK_CONFIGURE_PATH instead.
rm -f "$stage"/lib/*.la
rm -rf "${stage:?}/lib/pkgconfig" "${stage:?}/bin"

cp "$src/LICENSE.md" "$stage/LICENSE.md"
printf '%s\n' "${cmd[@]}" > "$stage/build-config.txt"

compiler=$("$cc" --version | sed -n 1p)
json_escape() {
  sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\r' | tr '\n\t' '  ' | sed 's/ *$//'
}
cat > "$stage/manifest.json" <<EOF
{
  "library": "imagemagick",
  "version": "$IMAGEMAGICK_VERSION",
  "target": "$target",
  "source_url": "$IMAGEMAGICK_URL",
  "source_sha256": "$IMAGEMAGICK_SHA256",
  "config": "$(json_escape < "$stage/build-config.txt")",
  "compiler": "$(printf '%s\n' "$compiler" | json_escape)",
  "commit": "${GITHUB_SHA:-local}"
}
EOF

tar -czf "$dist/imagemagick-$target.tar.gz" -C "$stage" .
echo "wrote $dist/imagemagick-$target.tar.gz"
