# imagemagick

ImageMagick release builds for Entoli.

Builds the pinned upstream tarball (`versions.sh`) with no modules, without
Magick++, Perl or X, and with no external delegates. Publishes per-target static
libraries as `imagemagick-<version>` releases with `SHA256SUMS`.

Targets: `android-arm64`, `ios-device-arm64`, `ios-simulator-arm64`,
`macos-arm64`, `linux-x64`, `win-x64`.

ImageMagick is under the ImageMagick License, an Apache-2.0 derivative.
