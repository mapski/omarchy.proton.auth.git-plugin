# Disposable fixture only. Advance the date/digest together after a reviewed
# dependency update; never freeze these versions on users' rolling desktops.
FROM archlinux:base-devel@sha256:949ecb1661609ab7e8f6854ba03efd62792e7a796313738e94b040c095c20d91
RUN printf 'Server = https://archive.archlinux.org/repos/2026/11/28/$repo/os/$arch\n' > /etc/pacman.d/mirrorlist \
 && pacman -Syyu --noconfirm --needed quickshell qt6-declarative qt6-svg qt6-multimedia qt6-5compat qt6-imageformats python-cryptography nodejs jq git sway mesa ttf-dejavu ttf-jetbrains-mono-nerd dbus libsecret wl-clipboard \
 && pacman -Scc --noconfirm
# Official Omarchy v4.6.0.
ARG OMARCHY_REV=1b37ae97a9c2f52ed8ad156182f6b6505175d10e
RUN git init /opt/omarchy \
 && git -C /opt/omarchy remote add origin https://github.com/omacom/omarchy.git \
 && git -C /opt/omarchy fetch --depth=1 origin "$OMARCHY_REV" \
 && git -C /opt/omarchy checkout --detach FETCH_HEAD \
 && test "$(git -C /opt/omarchy rev-parse HEAD)" = "$OMARCHY_REV" \
 && useradd --create-home --uid 1000 fixture
# No ambient scheduling privilege is needed for a headless test compositor.
RUN setcap -r /usr/bin/sway
# Quickshell uses private Qt APIs: rebuild the pinned release against this
# snapshot's Qt instead of accepting the distro package's ABI mismatch.
ARG QUICKSHELL_REV=4f508be500dea6e5732cc3d50382a0048b17e7b1
RUN pacman -Sy --noconfirm --needed cmake ninja qt6-shadertools spirv-tools cli11 wayland-protocols vulkan-headers \
 && git init /tmp/quickshell \
 && git -C /tmp/quickshell remote add origin https://github.com/quickshell-mirror/quickshell.git \
 && git -C /tmp/quickshell fetch --depth=1 origin "$QUICKSHELL_REV" \
 && git -C /tmp/quickshell checkout --detach FETCH_HEAD \
 && test "$(git -C /tmp/quickshell rev-parse HEAD)" = "$QUICKSHELL_REV" \
 && cmake -S /tmp/quickshell -B /tmp/quickshell/build -GNinja -DCMAKE_BUILD_TYPE=Release -DDISTRIBUTOR=protonauth-ci-fixture \
 && cmake --build /tmp/quickshell/build --parallel 4 \
 && cmake --install /tmp/quickshell/build \
 && rm -rf /tmp/quickshell \
 && pacman -Scc --noconfirm
USER fixture
ENV HOME=/home/fixture OMARCHY_PATH=/opt/omarchy PYTHONDONTWRITEBYTECODE=1
WORKDIR /workspace
CMD ["dbus-run-session", "bash", "tests/ci/render.sh"]
