# Build reference / مرجع البناء

- Source: official Mesa 26.1.6 (https://archive.mesa3d.org/mesa-26.1.6.tar.xz)
  + `mesa-26.1.6-liverpool.patch` (8 files, +26 lines: Liverpool PCI IDs
  0x9920/9922/9923, CHIP_LIVERPOOL GFX7, SPOOKY/STARSHA split,
  raster_config 0x2a00161a for 2 SE / 4 RB, GS depth 32, L2 handling,
  LLVM "bonaire", radeon winsys GFX7/max_tcc=4/max_se=2, radeon_surface enum).
- Built externally in a Kali rolling chroot matching the target:
  glibc 2.43-9, libdrm 2.4.134-3, LLVM 21.1.8 (soname libLLVM.so.21.1),
  libva 2.24.1, libvulkan 1.4.363.
- Meson options:

```bash
meson setup build --prefix=$HOME/mesa-liverpool-test \
  --libdir=lib/x86_64-linux-gnu --buildtype=release \
  -Dgallium-drivers=radeonsi -Dvulkan-drivers=amd -Dplatforms=x11 \
  -Dllvm=enabled -Damd-use-llvm=true -Dgallium-va=enabled \
  -Dvideo-codecs=h264dec -Dgbm=enabled -Degl=enabled -Dglx=dri \
  -Dgallium-rusticl=false -Dvalgrind=disabled
ninja -C build && ninja -C build install
```

- Package: prefix tarred and xz -9 compressed (8.2MB), split base64 into
  `dist/*.b64.part*` for repository hosting; installer reassembles and
  verifies SHA-256
  `9971994788f1f23ec974d45e5cf1dc2ffaa684da6c77d72211a8101ad2fc71d6`
  before extracting. The Vulkan ICD absolute library path is rewritten by
  the installer for the installing user.
- Verified on PS4 Slim CUH-2216A (Belize, PCI 1002:9923), Kali rolling:
  renderer `AMD LVP2C-A0 (radeonsi, liverpool, ACO)`, RADV
  `max_render_backends = 4`, clean OpenArena textures, VAAPI H.264.
