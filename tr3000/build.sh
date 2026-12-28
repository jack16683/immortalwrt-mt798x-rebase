#!/usr/bin/env bash
set -euo pipefail
base=$PWD
target=cudy_tr3000-v1-mtkuboot
jobs=$(($(nproc)+1))
core_sha=8ded8c0519e8c10cecdc0e41f1317e798c47947f7337c91a562600ab3ce60925
core_url=https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-linux-arm64-v1.19.36.gz
packages=(
  luci luci-app-firewall luci-app-package-manager luci-i18n-base-zh-cn
  kmod-mt_wifi kmod-conninfra kmod-warp kmod-mediatek_hnat hnat-detect
  wifi-dats mtwifi-cfg-ucode luci-app-mtwifi-cfg luci-app-turboacc-mtk
  luci-app-openclash luci-compat dnsmasq-full bash curl ca-bundle ip-full
  ruby ruby-yaml kmod-tun unzip kmod-inet-diag kmod-nft-tproxy kmod-nft-socket
  kmod-usb3 kmod-usb-net kmod-usb-net-rndis kmod-usb-net-cdc-ether
  kmod-usb-net-cdc-ncm kmod-usb-net-huawei-cdc-ncm kmod-usb-net-qmi-wwan
  kmod-usb-net-cdc-mbim kmod-usb-wdm kmod-usb-acm kmod-usb-serial-option
  kmod-usb-serial-qualcomm kmod-usb-net-rtl8152 usb-modeswitch usbutils
  uqmi umbim comgt-ncm luci-proto-qmi luci-proto-mbim luci-proto-ncm
)
fetch_repo() {
  git init -q "$2"
  git -C "$2" remote add origin "https://github.com/$1.git"
  git -C "$2" fetch --depth 1 origin "$3" || git -C "$2" fetch --depth 1 origin "$3"
  git -C "$2" checkout -q --detach FETCH_HEAD
  test "$(git -C "$2" rev-parse HEAD)" = "$3"
}
if [[ $1 == init ]]; then
  sudo rm -rf /usr/local/lib/android /usr/share/dotnet /opt/ghc
  df -h /
  sudo apt-get -o Acquire::Retries=3 update -qq
  sudo env DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
    build-essential binutils bison flex gawk gettext libncurses-dev libssl-dev \
    python3 python3-setuptools python3-pyelftools python3-dev python3-ply swig \
    unzip zlib1g-dev file wget curl rsync git subversion time xsltproc \
    libelf-dev libtool patch ccache cmake ninja-build pkgconf gperf help2man \
    device-tree-compiler squashfs-tools zstd cpio bc libgmp-dev libmpc-dev \
    g++-multilib gcc-multilib libreadline-dev libyaml-dev autoconf automake \
    libltdl-dev texinfo libglib2.0-dev intltool libxml-parser-perl
  test "$(git -C src rev-parse HEAD)" = "$SRC_REV"
  fetch_repo vernesong/OpenClash oc "$OC_REV"
  curl -fLSs --retry 5 --retry-all-errors -o core.gz "$core_url"
  echo "$core_sha  core.gz" | sha256sum -c -
  exit
fi
cd src
case "$1" in
configure)
  cat > feeds.conf <<'EOF'
src-git packages https://github.com/immortalwrt/packages.git^d9d90fbce5d96da98e82d631cdc9601fca70882b
src-git luci https://github.com/immortalwrt/luci.git^5dac2a419ba34bf1c300a7aa54e0afc09489515d
src-git routing https://github.com/openwrt/routing.git^373928afa46e63cbe273d037397b7ba52a47fb23
EOF
  cp -a ../oc/luci-app-openclash package/
  sed -i '/^PKG_NAME:=luci-app-openclash/a PKG_BUILD_DEPENDS:=luci-base/host' package/luci-app-openclash/Makefile
  ./scripts/feeds update -a || ./scripts/feeds update -a
  ./scripts/feeds install -a
  mkdir -p files/etc/openclash/core
  gzip -dc ../core.gz > files/etc/openclash/core/clash_meta
  chmod 755 files/etc/openclash/core/clash_meta
  file files/etc/openclash/core/clash_meta | grep 'ARM aarch64'
  cat > .config <<'EOF'
CONFIG_TARGET_mediatek=y
CONFIG_TARGET_mediatek_filogic=y
CONFIG_TARGET_mediatek_filogic_DEVICE_cudy_tr3000-v1-mtkuboot=y
CONFIG_CCACHE=y
CONFIG_BUILD_LOG=y
CONFIG_JSON_OVERVIEW_IMAGE_INFO=y
CONFIG_LUCI_LANG_zh_Hans=y
CONFIG_PACKAGE_luci-i18n-mtwifi-cfg-zh-cn=y
CONFIG_PACKAGE_luci-i18n-turboacc-mtk-zh-cn=y
CONFIG_PACKAGE_default-settings-chn=y
CONFIG_PACKAGE_kmod-tcp-bbr=y
CONFIG_PACKAGE_iwinfo-ucode=y
CONFIG_PACKAGE_wireless-tools=y
CONFIG_PACKAGE_mtkhqos_util=y
CONFIG_PACKAGE_mii_mgr=y
CONFIG_PACKAGE_switch=y
CONFIG_PACKAGE_datconf=y
CONFIG_PACKAGE_ucode-mod-datconf=y
CONFIG_PACKAGE_l1util=y
CONFIG_PACKAGE_ucode-mod-l1parser=y
CONFIG_PACKAGE_kvcedit=y
CONFIG_PACKAGE_libkvcutil=y
CONFIG_PACKAGE_wpad-openssl=y
CONFIG_PACKAGE_firewall4=y
CONFIG_PACKAGE_dnsmasq_full_nftset=y
CONFIG_PACKAGE_kmod-nft-nat=y
# OpenClash uses firewall4/nftables. Legacy ip_tables is not built by this kernel.
# CONFIG_PACKAGE_kmod-nft-compat is not set
# CONFIG_PACKAGE_kmod-nf-ipt is not set
# CONFIG_RUBY_ENABLE_YJIT is not set
CONFIG_PACKAGE_kmod-usb-serial-wwan=y
CONFIG_PACKAGE_kmod-usb-net-asix-ax88179=y
CONFIG_PACKAGE_kmod-usb-net-cdc-eem=y
# CONFIG_PACKAGE_dnsmasq is not set
# CONFIG_PACKAGE_ip-tiny is not set
# CONFIG_PACKAGE_kmod-mt7915e is not set
# CONFIG_PACKAGE_kmod-mt76 is not set
# CONFIG_PACKAGE_luci-app-ttyd is not set
# CONFIG_PACKAGE_luci-app-upnp is not set
# CONFIG_PACKAGE_luci-app-autoreboot is not set
# CONFIG_PACKAGE_luci-app-eqos-mtk is not set
EOF
  grep -E '^(# )?CONFIG_(MTK_|CONNINFRA_|WARP_|WED_|first_card)' defconfig/mt7981-ax3000.config >> .config
  printf 'CONFIG_PACKAGE_%s=y\n' "${packages[@]}" >> .config
  make defconfig
  ./scripts/diffconfig.sh > ../seed.config
  grep -E '^CONFIG_TARGET.*DEVICE.*=y|^CONFIG_MTK_MT_WIFI_DRIVER|^CONFIG_PACKAGE_luci-app-.*=y' .config
  bad=0
  for p in "${packages[@]}"; do
    grep -Fxq "CONFIG_PACKAGE_$p=y" .config || { echo "::error::missing config $p"; bad=1; }
  done
  for k in TARGET_mediatek_filogic_DEVICE_$target MTK_MT_WIFI_DRIVER_VERSION_7673 MTK_CHIP_MT7981 PACKAGE_dnsmasq_full_nftset; do
    grep -Fxq "CONFIG_$k=y" .config || { echo "::error::missing $k"; bad=1; }
  done
  test "$bad" = 0
  ! grep -Ex 'CONFIG_PACKAGE_(kmod-mt7915e|kmod-mt76|kmod-nf-ipt|kmod-nft-compat|dnsmasq|ip-tiny)=y' .config || exit 1
  ;;
download)
  make -j8 download || make -j2 download V=s
  ;;
compile)
  df -h /
  make -j"$jobs" 2>&1 | tee ../compile.log || make -j1 V=s 2>&1 | tee ../retry.log
  ;;
verify)
  dest=$base/out
  dir=$PWD/bin/targets/mediatek/filogic
  mkdir -p "$dest" "$base/test"
  img=$(find "$dir" -maxdepth 1 -name "*$target-squashfs-sysupgrade.bin" -print -quit)
  man=$(find "$dir" -maxdepth 1 -name "*$target*.manifest" -print -quit)
  test -s "$img"
  test -s "$man"
  test "$(stat -c %s "$img")" -lt 117440512
  tar -xf "$img" -C "$base/test"
  root=$base/test/sysupgrade-$target
  grep -F "$target" "$root/CONTROL"
  python3 - "$root/kernel" <<'PY'
import sys
data = open(sys.argv[1], 'rb').read()
assert b'cudy,tr3000-v1-mtkuboot\0' in data
i = data.index(b'partition@5c0000\0')
assert bytes.fromhex('005c000007000000') in data[i:i+256]
print('TR3000 MTK U-Boot UBI offset 0x5c0000, size 112 MiB')
PY
  unsquashfs -ll "$root/root" > ../image-files.txt
  grep -E 'mt_wifi\.ko|clash_meta|WIFI_RAM_CODE_MT7981' ../image-files.txt
  grep -q 'mt_wifi\.ko' ../image-files.txt
  unsquashfs -cat "$root/root" etc/openclash/core/clash_meta | cmp - files/etc/openclash/core/clash_meta
  for p in "${packages[@]}"; do
    grep -F -e "$p " -e "$p-" "$man" >/dev/null || echo "::warning::Check package name for $p in manifest"
  done
  cp "$img" "$man" "$dir"/*.buildinfo ../seed.config ../image-files.txt "$dest/"
  cp .config "$dest/full.config"
  cp feeds.conf "$dest/"
  printf 'source=%s\nopenclash=%s\ncore=%s\ncore_gz_sha256=%s\n' "$SRC_REV" "$OC_REV" "$core_url" "$core_sha" > "$dest/sources.txt"
  cd "$dest"
  sha256sum * > SHA256SUMS
  sha256sum *.bin
  ;;
*) exit 2 ;;
esac
