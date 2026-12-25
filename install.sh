#!/bin/bash
# ps4-kali-gpu-fix — Mesa Liverpool + Xorg glamor fix for Kali Linux on PS4
# مثبّت صغير: يفعّل GPU الحقيقي (Liverpool) على كالي لينكس في PS4
#
# Usage / الاستخدام:
#   curl -fsSL https://raw.githubusercontent.com/tmoath07-svg/ps4-kali-gpu-fix/main/install.sh | bash
#   bash install.sh --check      # فحص فقط بدون تغيير / check only, no changes
#   bash install.sh --uninstall  # تراجع كامل / full rollback
#
# No reboot, no kernel/payload change, no system library replacement.
# بدون إعادة تشغيل، بدون تغيير Kernel/Payload، بدون استبدال مكتبات النظام.
set -u

VERSION="1.0.0"
BASE_URL="${PS4_GPU_FIX_BASE_URL:-https://raw.githubusercontent.com/tmoath07-svg/ps4-kali-gpu-fix/main/dist}"
TARBALL="mesa-liverpool-26.1.6.tar.xz"
TARBALL_SHA256="9971994788f1f23ec974d45e5cf1dc2ffaa684da6c77d72211a8101ad2fc71d6"
PARTS="aa ab ac ad ae"
PREFIX="$HOME/mesa-liverpool-test"
LIBDIR="$PREFIX/lib/x86_64-linux-gnu"
STATE_DIR="$HOME/.local/share/ps4-kali-gpu-fix"
XORG_CONF="/etc/X11/xorg.conf.d/20-ps4-gpu.conf"
MARKER_BEGIN="# >>> ps4-kali-gpu-fix >>>"
MARKER_END="# <<< ps4-kali-gpu-fix <<<"
MODE="install"
[ "${1:-}" = "--check" ] && MODE="check"
[ "${1:-}" = "--uninstall" ] && MODE="uninstall"
if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  sed -n '2,12p' "$0" 2>/dev/null || echo "ps4-kali-gpu-fix $VERSION: --check | --uninstall | (install)"
  exit 0
fi

say()  { printf '%s\n' "$*"; }
step() { printf '\n[%s] %s\n' "$1" "$2"; }
die()  { printf '\n✗ %s\n' "$*" >&2; exit 1; }

# ---------- checks / الفحوصات ----------
check_hardware() {
  [ "$(uname -m)" = "x86_64" ] || die "Not x86_64. / المعمارية ليست x86_64، توقف."
  local found=""
  for d in /sys/bus/pci/devices/*/; do
    local vendor device
    vendor=$(cat "$d/vendor" 2>/dev/null || true)
    device=$(cat "$d/device" 2>/dev/null || true)
    if [ "$vendor" = "0x1002" ]; then
      case "$device" in
        0x9920|0x9922|0x9923) found="$device" ;;
      esac
    fi
  done
  [ -n "$found" ] || die "No PS4 Liverpool GPU found (PCI 1002:9920/9922/9923). Nothing changed. / لم يُعثر على كرت PS4 Liverpool، لم يتغير شيء."
  say "✓ PS4 Liverpool GPU: 1002:${found#0x} / وُجد كرت Liverpool"
}

check_system() {
  local glibc
  glibc=$(ldd --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+$' || true)
  say "  glibc: ${glibc:-unknown} (need >= 2.43 / يلزم 2.43 أو أحدث)"
  case "$glibc" in
    2.4[3-9]|2.[5-9][0-9]|[3-9].*) : ;;
    *) die "glibc too old for this Mesa build. Nothing changed. / glibc أقدم من اللازم لهذا البناء، لم يتغير شيء." ;;
  esac
  if ldconfig -p 2>/dev/null | grep -q 'libLLVM\.so\.21\.1'; then
    say "✓ libLLVM.so.21.1 found / موجود"
  else
    die "libLLVM.so.21.1 not found (need LLVM 21.1, Kali rolling). Nothing changed. / مكتبة LLVM 21.1 غير موجودة، لم يتغير شيء."
  fi
  if ldconfig -p 2>/dev/null | grep -q 'libdrm\.so\.2'; then
    say "✓ libdrm.so.2 found / موجود"
  else
    die "libdrm.so.2 not found. Nothing changed. / libdrm غير موجود، لم يتغير شيء."
  fi
  for t in tar xz sha256sum base64; do
    command -v "$t" >/dev/null || die "Missing tool: $t / أداة ناقصة: $t"
  done
  command -v curl >/dev/null || command -v wget >/dev/null || die "Need curl or wget. / يلزم curl أو wget."
}

download() { # url dest
  if command -v curl >/dev/null; then curl -fsSL "$1" -o "$2"; else wget -q "$1" -O "$2"; fi
}

env_block() {
  cat <<EOF
$MARKER_BEGIN
if [ -d "\$HOME/mesa-liverpool-test/lib/x86_64-linux-gnu" ]; then
  export LD_LIBRARY_PATH="\$HOME/mesa-liverpool-test/lib/x86_64-linux-gnu\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
  export LIBGL_DRIVERS_PATH="\$HOME/mesa-liverpool-test/lib/x86_64-linux-gnu/dri:/usr/lib/x86_64-linux-gnu/dri"
  export MESA_LOADER_DRIVER_OVERRIDE=radeonsi
  export VK_ICD_FILENAMES="\$HOME/mesa-liverpool-test/share/vulkan/icd.d/radeon_icd.x86_64.json:/usr/share/vulkan/icd.d/lvp_icd.json"
  export LIBVA_DRIVERS_PATH="\$HOME/mesa-liverpool-test/lib/x86_64-linux-gnu/dri"
  export GBM_BACKENDS_PATH="\$HOME/mesa-liverpool-test/lib/x86_64-linux-gnu/gbm:/usr/lib/x86_64-linux-gnu/gbm"
  export __EGL_VENDOR_LIBRARY_FILENAMES="\$HOME/mesa-liverpool-test/share/glvnd/egl_vendor.d/50_mesa.json"
fi
$MARKER_END
EOF
}

strip_block() { # file
  [ -f "$1" ] || return 0
  sed -i "/^# >>> ps4-kali-gpu-fix >>>$/,/^# <<< ps4-kali-gpu-fix <<<$/d" "$1"
}

# ---------- uninstall / التراجع ----------
if [ "$MODE" = "uninstall" ]; then
  step 1 "Rollback / التراجع عن كل التغييرات"
  rm -f "$HOME/.config/environment.d/50-mesa-liverpool.conf"
  for f in "$HOME/.profile" "$HOME/.zprofile" "$HOME/.xsessionrc"; do strip_block "$f"; done
  systemctl --user unset-environment LD_LIBRARY_PATH LIBGL_DRIVERS_PATH \
    MESA_LOADER_DRIVER_OVERRIDE VK_ICD_FILENAMES LIBVA_DRIVERS_PATH \
    GBM_BACKENDS_PATH __EGL_VENDOR_LIBRARY_FILENAMES 2>/dev/null || true
  if [ -f "$STATE_DIR/xorg-backup-path" ]; then
    XBAK=$(cat "$STATE_DIR/xorg-backup-path")
    if [ -n "$XBAK" ] && [ -f "$XBAK" ]; then
      say "Restoring Xorg config (sudo needed: it is a system file) / استعادة إعداد Xorg (يلزم sudo لأنه ملف نظام)"
      sudo cp -a "$XBAK" "$XORG_CONF" || say "! Could not restore Xorg config; backup kept at $XBAK"
    fi
  fi
  rm -rf "$PREFIX"
  say "✓ Removed Mesa Liverpool prefix and session settings. Log out/in to finish."
  say "✓ حُذفت نسخة Mesa وإعدادات الجلسة. سجّل خروجًا ودخولًا للإنهاء."
  say "  Backups kept in ~/.ps4-kali-gpu-fix-backup-* / النسخ الاحتياطية باقية"
  exit 0
fi

say "ps4-kali-gpu-fix $VERSION — Kali Linux on PS4 GPU fix"
say "إصلاح GPU لكالي لينكس على PS4: glamor + Mesa Liverpool"

step 1 "Checking hardware and system / فحص العتاد والنظام"
check_hardware
check_system
if [ -f "$XORG_CONF" ]; then
  say "  Xorg config: $(grep -i AccelMethod "$XORG_CONF" | head -1 | sed 's/^ *//')"
else
  say "  Xorg config $XORG_CONF not found (glamor step will be skipped)"
fi
if [ "$MODE" = "check" ]; then
  say ""
  say "✓ Check passed. No changes made. Run without --check to install."
  say "✓ الفحص ناجح. ما تغيّر شيء. شغّل بدون --check للتثبيت."
  exit 0
fi

step 2 "Backing up current settings / نسخ احتياطي للإعدادات الحالية"
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.ps4-kali-gpu-fix-backup-$STAMP"
mkdir -p "$BACKUP" "$STATE_DIR"
for f in "$HOME/.profile" "$HOME/.zprofile" "$HOME/.xsessionrc" \
         "$HOME/.config/environment.d/50-mesa-liverpool.conf"; do
  [ -f "$f" ] && cp -a "$f" "$BACKUP/$(basename "$f")"
done
[ -f "$XORG_CONF" ] && cp -a "$XORG_CONF" "$BACKUP/20-ps4-gpu.conf" 2>/dev/null || true
echo "$BACKUP" > "$STATE_DIR/backup-path"
say "✓ Backup: $BACKUP"

step 3 "Xorg glamor fix / إصلاح تسريع Xorg"
if [ -f "$XORG_CONF" ] && grep -qiE 'AccelMethod[[:space:]]+"none"' "$XORG_CONF"; then
  say "Found AccelMethod \"none\" (software rendering). Fixing needs sudo (system file)."
  say "وُجد AccelMethod none (رسم برمجي). الإصلاح يلزم sudo لأنه ملف نظام."
  sudo cp -a "$XORG_CONF" "$XORG_CONF.ps4-kali-gpu-fix.bak-$STAMP" \
    || die "sudo failed; nothing else changed yet. / فشل sudo، لم يتغير شيء بعد."
  echo "$XORG_CONF.ps4-kali-gpu-fix.bak-$STAMP" > "$STATE_DIR/xorg-backup-path"
  sudo sed -i -E 's/(AccelMethod[[:space:]]+)"none"/\1"glamor"/I; /Option[[:space:]]+"ShadowFB"/Id' "$XORG_CONF"
  say "✓ AccelMethod is now glamor. Takes effect at next display-manager restart or reboot (your choice, not automatic)."
  say "✓ صار glamor. يسري عند إعادة تشغيل مدير العرض أو الجهاز باختيارك، مو تلقائيًا."
else
  say "✓ No AccelMethod \"none\" found; nothing to fix here. / لا يوجد none، لا شيء يُصلح هنا."
fi

step 4 "Downloading Mesa Liverpool package / تحميل حزمة Mesa Liverpool"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
for p in $PARTS; do
  say "  part $p ..."
  download "$BASE_URL/$TARBALL.b64.part$p" "$TMP/part$p" \
    || die "Download failed (part $p). Check internet and retry. / فشل التحميل، تأكد من الإنترنت وحاول مجددًا."
done
cat "$TMP"/partaa "$TMP"/partab "$TMP"/partac "$TMP"/partad "$TMP"/partae \
  | base64 -d > "$TMP/$TARBALL" || die "Package decode failed. / فشل فك ترميز الحزمة."
echo "$TARBALL_SHA256  $TMP/$TARBALL" | sha256sum -c - >/dev/null \
  || die "SHA-256 mismatch! Package not trusted, aborting. / بصمة SHA-256 غير مطابقة، إلغاء."
say "✓ SHA-256 verified / البصمة متطابقة"

step 5 "Installing to ~/mesa-liverpool-test / التثبيت في مجلد المستخدم"
tar -xJf "$TMP/$TARBALL" -C "$TMP" || die "Extract failed. / فشل فك الحزمة."
[ -d "$TMP/mesa-liverpool-test" ] || die "Unexpected package layout. / بنية حزمة غير متوقعة."
if [ -d "$PREFIX" ]; then
  mv "$PREFIX" "$PREFIX.old-$STAMP"
  say "  Previous prefix kept as ~/mesa-liverpool-test.old-$STAMP"
fi
mv "$TMP/mesa-liverpool-test" "$PREFIX"
# Vulkan ICD contains an absolute path from the build machine; fix it for this user.
sed -i "s|/home/kali/mesa-liverpool-test|$PREFIX|g" \
  "$PREFIX/share/vulkan/icd.d/radeon_icd.x86_64.json"
say "✓ Installed (system Mesa untouched) / ثُبّت دون لمس Mesa النظام"

step 6 "Making it the session default / جعله الافتراضي للجلسة"
mkdir -p "$HOME/.config/environment.d"
cat > "$HOME/.config/environment.d/50-mesa-liverpool.conf" <<EOF
# ps4-kali-gpu-fix: Mesa Liverpool default for user session. Rollback: install.sh --uninstall
LD_LIBRARY_PATH=$LIBDIR
LIBGL_DRIVERS_PATH=$LIBDIR/dri:/usr/lib/x86_64-linux-gnu/dri
MESA_LOADER_DRIVER_OVERRIDE=radeonsi
VK_ICD_FILENAMES=$PREFIX/share/vulkan/icd.d/radeon_icd.x86_64.json:/usr/share/vulkan/icd.d/lvp_icd.json
LIBVA_DRIVERS_PATH=$LIBDIR/dri
GBM_BACKENDS_PATH=$LIBDIR/gbm:/usr/lib/x86_64-linux-gnu/gbm
__EGL_VENDOR_LIBRARY_FILENAMES=$PREFIX/share/glvnd/egl_vendor.d/50_mesa.json
EOF
for f in "$HOME/.profile" "$HOME/.zprofile" "$HOME/.xsessionrc"; do
  touch "$f"
  strip_block "$f"
  env_block >> "$f"
done
systemctl --user set-environment \
  LD_LIBRARY_PATH="$LIBDIR" \
  LIBGL_DRIVERS_PATH="$LIBDIR/dri:/usr/lib/x86_64-linux-gnu/dri" \
  MESA_LOADER_DRIVER_OVERRIDE=radeonsi \
  VK_ICD_FILENAMES="$PREFIX/share/vulkan/icd.d/radeon_icd.x86_64.json:/usr/share/vulkan/icd.d/lvp_icd.json" \
  LIBVA_DRIVERS_PATH="$LIBDIR/dri" \
  GBM_BACKENDS_PATH="$LIBDIR/gbm:/usr/lib/x86_64-linux-gnu/gbm" \
  __EGL_VENDOR_LIBRARY_FILENAMES="$PREFIX/share/glvnd/egl_vendor.d/50_mesa.json" \
  2>/dev/null || true
say "✓ Session default set. New apps and next login use Liverpool."
say "✓ صار الافتراضي. التطبيقات الجديدة وتسجيل الدخول القادم يستخدمون Liverpool."

step 7 "Verifying / التحقق"
if command -v glxinfo >/dev/null && [ -n "${DISPLAY:-}" ]; then
  RENDERER=$(LD_LIBRARY_PATH="$LIBDIR" LIBGL_DRIVERS_PATH="$LIBDIR/dri:/usr/lib/x86_64-linux-gnu/dri" \
    MESA_LOADER_DRIVER_OVERRIDE=radeonsi glxinfo -B 2>/dev/null \
    | grep -i 'OpenGL renderer' || true)
  say "  $RENDERER"
  case "$RENDERER" in
    *liverpool*) say "✓ Liverpool is active / Liverpool شغال" ;;
    *) say "! Renderer does not show liverpool yet. Log out/in and run: glxinfo -B"
       say "! لم يظهر liverpool بعد. سجّل خروجًا ودخولًا ثم شغّل glxinfo -B" ;;
  esac
else
  say "  glxinfo/DISPLAY unavailable here; after login run: glxinfo -B"
  say "  التحقق الرسومي غير متاح هنا؛ بعد تسجيل الدخول شغّل glxinfo -B"
fi

say ""
say "Done. No reboot was performed. Rollback: bash install.sh --uninstall"
say "انتهى. ما صارت إعادة تشغيل. للتراجع: bash install.sh --uninstall"
say "Note: heavy uncapped gaming can heat the PS4; cap FPS at 60 for long sessions."
say "تنبيه: اللعب الثقيل دون قيد فريمات يسخّن الجهاز؛ قيّد FPS عند 60 للجلسات الطويلة."
