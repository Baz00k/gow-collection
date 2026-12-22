# syntax=docker/dockerfile:1.4
ARG BASE_APP_IMAGE

# hadolint ignore=DL3006
FROM ${BASE_APP_IMAGE}

# -----------------------------------------------------------------------------
# RPM Fusion and runtime packages
# -----------------------------------------------------------------------------
# ffmpeg and x264 come from RPM Fusion. One layer, so repo metadata never lands
# in the image.
# hadolint ignore=DL3041
RUN --mount=type=cache,id=dnf,target=/var/cache/libdnf5,sharing=locked <<'_INSTALL_PACKAGES' bash
set -eux

# The release RPMs are republished in place, so a pinned checksum goes stale.
# Verify their signatures instead, with the keys Fedora ships. The separate
# keyring and _pkgverify_level reject other signers and unsigned files.
dnf install -y --setopt=keepcache=True distribution-gpg-keys
fedora=$(rpm -E %fedora)
for repo in free nonfree; do
    release_rpm="/tmp/rpmfusion-${repo}-release.rpm"
    keyring="/tmp/rpmfusion-${repo}-keyring"
    curl -fsSL --retry 5 --retry-all-errors -o "${release_rpm}" \
        "https://download1.rpmfusion.org/${repo}/fedora/rpmfusion-${repo}-release-${fedora}.noarch.rpm"
    mkdir "${keyring}"
    rpmkeys --dbpath "${keyring}" --import \
        "/usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-${repo}-fedora-${fedora}"
    rpmkeys --dbpath "${keyring}" --define '_pkgverify_level all' --checksig "${release_rpm}"
done
dnf install -y --setopt=keepcache=True \
    /tmp/rpmfusion-free-release.rpm \
    /tmp/rpmfusion-nonfree-release.rpm
dnf config-manager setopt fedora-cisco-openh264.enabled=1
dnf remove -y distribution-gpg-keys
rm -rf /tmp/rpmfusion-*

packages=(
    # Gaming overlays/performance helpers
    gamemode
    terra-mangohud.x86_64
    terra-mangohud.i686

    # PipeWire audio stack: this container replaces Wolf's PulseAudio with
    # PipeWire + WirePlumber so WiVRn can route VR audio to the headset
    pipewire
    pipewire-pulseaudio
    pipewire-utils
    wireplumber

    # mDNS discovery (headset finds the server) and D-Bus runtime
    avahi
    avahi-tools
    dbus-daemon
    dbus-tools
    nss-mdns

    # Shared libraries the source-built WiVRn server links against
    # (proven by ldd closure in the build cleanup step — keep this list
    # tight; anything unused just bloats the Wolf pull)
    boost-iostreams
    ffmpeg-libs
    x264-libs
    libva
    libdrm
    libglvnd-opengl
    openvr-api
    libarchive
    libnotify
    librsvg2
    libpng
    libbsd

    # General desktop integration helpers used by Steam and launchers
    file
    lsb-release
    xwininfo
    xdg-user-dirs
    xdg-utils
    xz
    zenity
    desktop-file-utils

    # Vulkan diagnostics
    vulkan-tools

    # Fonts
    dejavu-fonts-all
    google-noto-fonts-common

    # Scripting utilities used by init and helper scripts
    jq
    python3
)

dnf install -y --setopt=install_weak_deps=False --setopt=keepcache=True "${packages[@]}"

dnf install -y --setopt=install_weak_deps=False --setopt=keepcache=True --from-repo=terra steam

# Same layer as the fonts, so the cache is not stored twice.
fc-cache -f -v
_INSTALL_PACKAGES

# -----------------------------------------------------------------------------
# WiVRn Server (source build)
# -----------------------------------------------------------------------------
# Fedora lags upstream (client and server versions must match), so build the
# pinned release from source. Monado is fetched by CMake at the pinned
# monado-rev commit.
#
# Everything — build-deps install, compile, install, and toolchain removal —
# happens in a SINGLE layer so the ~1GB of headers/compilers never lands in
# the image. A multi-stage builder is not an option: repo policy requires
# exactly one FROM (${BASE_APP_IMAGE}).
ARG WIVRN_VERSION
ARG WIVRN_TARBALL_URL
ARG WIVRN_TARBALL_SHA256
# hadolint ignore=DL3041
RUN --mount=type=cache,id=dnf,target=/var/cache/libdnf5,sharing=locked <<'_BUILD_WIVRN' bash
set -eux

build_packages=(
    cmake
    ninja-build
    gcc-c++
    git
    pkgconf-pkg-config
    vulkan-headers
    vulkan-loader-devel
    glslc
    glslang-devel
    spirv-tools
    spirv-tools-devel
    ffmpeg-devel
    x264-devel
    libdrm-devel
    pipewire-devel
    avahi-devel
    avahi-glib-devel
    eigen3-devel
    json-devel
    cli11-devel
    glib2-devel
    dbus-devel
    libnotify-devel
    librsvg2-devel
    libarchive-devel
    libpng-devel
    openssl-devel
    boost-devel
    openxr-devel
    systemd-devel
    mesa-libEGL-devel
    nv-codec-headers
    bluez-libs-devel
    hidapi-devel
    libusb1-devel
    libuvc-devel
    opencv-devel
    openhmd-devel
    SDL2-devel
    wayland-devel
    wayland-protocols-devel
    libXrandr-devel
    libbsd-devel
    libcap-devel
    cjson-devel
    libjpeg-turbo-devel
    gstreamer1-devel
    gstreamer1-plugins-base-devel
    libva-devel
    librealsense-devel
    openvr-devel
)

dnf install -y --setopt=install_weak_deps=False --setopt=keepcache=True "${build_packages[@]}"

curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 --retry-max-time 60 \
    -o /tmp/wivrn.tar.gz "${WIVRN_TARBALL_URL}"
echo "${WIVRN_TARBALL_SHA256}  /tmp/wivrn.tar.gz" | sha256sum -c -
mkdir -p /tmp/wivrn
tar xzf /tmp/wivrn.tar.gz -C /tmp/wivrn --strip-components=1
rm -f /tmp/wivrn.tar.gz

cmake -S /tmp/wivrn -B /tmp/wivrn/build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    "-DGIT_TAG=v${WIVRN_VERSION}" \
    -DWIVRN_BUILD_CLIENT=OFF \
    -DWIVRN_BUILD_DASHBOARD=OFF \
    -DWIVRN_BUILD_SERVER=ON \
    -DWIVRN_BUILD_WIVRNCTL=ON \
    -DWIVRN_BUILD_TEST=OFF
cmake --build /tmp/wivrn/build
cmake --install /tmp/wivrn/build
rm -rf /tmp/wivrn

/usr/bin/wivrn-server --version | grep -q "${WIVRN_VERSION}"

# Drop the toolchain and headers again, then prove the installed server still
# resolves every shared library (dnf cannot know the source-built binaries
# need them; the survivors are re-pinned as runtime libs above).
dnf remove -y "${build_packages[@]}"

for bin in /usr/bin/wivrn-server /usr/bin/wivrnctl /usr/lib64/wivrn/libopenxr_wivrn.so; do
    if ldd "${bin}" | grep -q 'not found'; then
        echo "Missing shared libraries for ${bin}:"
        ldd "${bin}" | grep 'not found'
        exit 1
    fi
done

/usr/bin/wivrn-server --version

# Fold the rpmdb write-ahead log back into the database, so the layer does not
# carry both copies.
python3 -c 'import sqlite3; sqlite3.connect("/usr/lib/sysimage/rpm/rpmdb.sqlite").execute("PRAGMA wal_checkpoint(TRUNCATE)").fetchone()'
test ! -s /usr/lib/sysimage/rpm/rpmdb.sqlite-wal
rpm -q steam
_BUILD_WIVRN

# -----------------------------------------------------------------------------
# xrizer
# -----------------------------------------------------------------------------
ARG XRIZER_VERSION
ARG XRIZER_ZIP_URL
ARG XRIZER_ZIP_SHA256
ARG XRIZER_VRCLIENT_SHA256

# Install the pinned xrizer release as the OpenVR compatibility layer.
# Extract only the runtime library, not arbitrary paths from the ZIP.
# /opt/xrizer is WiVRn's first autodetection path and is shared into Steam.
RUN curl -fsSL --retry 5 --retry-all-errors -o /tmp/xrizer.zip "${XRIZER_ZIP_URL}" && \
    echo "${XRIZER_ZIP_SHA256}  /tmp/xrizer.zip" | sha256sum -c - && \
    mkdir -p /opt/xrizer/bin/linux64 && \
    python3 -c 'import shutil, sys, zipfile; z = zipfile.ZipFile(sys.argv[1]); src = z.open("xrizer-v" + sys.argv[3] + "/bin/linux64/vrclient.so"); dst = open(sys.argv[2], "wb"); shutil.copyfileobj(src, dst); dst.close(); src.close()' \
        /tmp/xrizer.zip /opt/xrizer/bin/linux64/vrclient.so "${XRIZER_VERSION}" && \
    echo "${XRIZER_VRCLIENT_SHA256}  /opt/xrizer/bin/linux64/vrclient.so" | sha256sum -c - && \
    grep -aFq 'IVRSystem_026' /opt/xrizer/bin/linux64/vrclient.so && \
    rm -f /tmp/xrizer.zip

# -----------------------------------------------------------------------------
# Overlay (WiVRn session init, startup, and config defaults)
# -----------------------------------------------------------------------------
COPY --chmod=755 overlay /

RUN mkdir -p /usr/games && \
    ln -sf /usr/bin/steam /usr/games/steam && \
    update-desktop-database /usr/share/applications

ARG IMAGE_SOURCE="https://github.com/Baz00k/gow-collection"

LABEL org.opencontainers.image.title="WiVRn + Steam for Games on Whales"
LABEL org.opencontainers.image.description="Native WiVRn VR streaming server with Steam in gamescope for Wolf"
LABEL org.opencontainers.image.authors="Baz00k"
LABEL org.opencontainers.image.source=$IMAGE_SOURCE
LABEL org.opencontainers.image.licenses="GPL-3.0-only"

# ENTRYPOINT is inherited from the base image (/opt/gow/entrypoint.sh).
