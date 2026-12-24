# imagemagick

ImageMagick release builds for Entoli.

`build.sh <target>` builds the tarball pinned in `versions.sh` into static
libraries (`libMagickCore`, `libMagickWand`), headers and the configuration they
load, and `.github/workflows/build.yml` publishes one release per version: tag
`imagemagick-<version>`, one archive per target, the pinned source tarball with
its upstream signature, and `SHA256SUMS`.

Targets: `android-arm64`, `ios-device-arm64`, `ios-simulator-arm64`,
`macos-arm64`, `linux-x64`, `win-x64`.

Each archive holds `include/ImageMagick-7/`, `lib/` (`libMagickCore-7.Q16.a`,
`libMagickWand-7.Q16.a`), `etc/ImageMagick-7/` and `share/ImageMagick-7/` (the
configuration the library reads at runtime), `LICENSE.md`, `build-config.txt`
with the configure line, and `manifest.json`. The library was configured with a
build-directory prefix, so a consumer sets `MAGICK_CONFIGURE_PATH` to the
archive's `etc/ImageMagick-7/` before `MagickWandGenesis()`.

Built static, with no loadable modules, without Magick++, Perl, utilities or X,
and with no external delegates: the shim feeds ImageMagick PAM or MIFF frames
that FFmpeg decoded, so ImageMagick's own coders need nothing else.

ImageMagick is under the ImageMagick License, an Apache-2.0 derivative.

Build locally with `./build.sh <target>` on a host that matches: Linux with
`ANDROID_NDK_LATEST_HOME` set for `android-arm64`, Linux for `linux-x64`, macOS
with Xcode for the Apple targets, MSYS2 MINGW64 for `win-x64`.
