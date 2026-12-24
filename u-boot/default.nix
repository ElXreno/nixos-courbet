{
  pkgs,
  src,
  patches ? [
    ./patches/0001-feat-dts-add-sm7150-xiaomi-courbet-devicetree.patch
    ./patches/0002-feat-pxe-add-centered-arrow-key-bootmenu-navigation.patch
    ./patches/0003-feat-courbet-add-config-and-NixOS-extlinux-env.patch
  ],
}:
let
  cross = pkgs.pkgsCross.aarch64-multiplatform;
  bootimg = import ../bootimg.nix;

  uboot = pkgs.stdenv.mkDerivation {
    pname = "u-boot-courbet";
    version = "2026.01-rc3-tauchgang";
    inherit src patches;

    postPatch = ''
      patchShebangs scripts tools
    '';

    nativeBuildInputs = [
      cross.stdenv.cc
      pkgs.bc
      pkgs.bison
      pkgs.flex
      pkgs.gzip
      pkgs.perl
      pkgs.pkg-config
      pkgs.python3
      pkgs.swig
      pkgs.which
      pkgs.xxd
    ];

    buildInputs = [
      pkgs.gnutls
      pkgs.libuuid
      pkgs.ncurses
      pkgs.openssl
      pkgs.zlib
    ];

    hardeningDisable = [ "all" ];
    dontStrip = true;

    configurePhase = ''
      runHook preConfigure
      make CROSS_COMPILE=${cross.stdenv.cc.targetPrefix} HOSTCFLAGS=-fcommon \
        qcom_defconfig qcom-phone.config tauchgang.config courbet.config
      runHook postConfigure
    '';

    buildPhase = ''
      runHook preBuild
      make CROSS_COMPILE=${cross.stdenv.cc.targetPrefix} HOSTCFLAGS=-fcommon \
        -j"$NIX_BUILD_CORES"
      gzip -n -9 -c u-boot-nodtb.bin > u-boot-nodtb.bin.gz
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 u-boot-nodtb.bin "$out/u-boot-nodtb.bin"
      install -Dm644 u-boot-nodtb.bin.gz "$out/u-boot-nodtb.bin.gz"
      install -Dm644 dts/upstream/src/arm64/${bootimg.dtb} "$out/${bootimg.dtb}"
      runHook postInstall
    '';
  };

  ubootImg =
    pkgs.runCommand "u-boot-courbet.img"
      {
        nativeBuildInputs = [ pkgs.android-tools ];
      }
      ''
        mkbootimg ${bootimg.args} \
          --kernel ${uboot}/u-boot-nodtb.bin.gz \
          --dtb ${uboot}/${bootimg.dtb} \
          -o "$out"
      '';
in
{
  inherit uboot ubootImg;
}
