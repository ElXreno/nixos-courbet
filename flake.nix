{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    linux = {
      url = "git+https://github.com/ElXreno/linux?ref=courbet-7.4&shallow=1";
      flake = false;
    };
    u-boot = {
      url = "github:sm7150-mainline/u-boot/tauchgang";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      linux,
      u-boot ? null,
      ...
    }:
    let
      inherit (nixpkgs) lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      pkgsAarch64 = nixpkgs.legacyPackages.aarch64-linux;
      llvm = pkgs.llvmPackages_22;

      kbuildFlags = [
        "ARCH=arm64"
        "LLVM=1"
        "HOSTCC=gcc"
        "HOSTCXX=g++"
        "HOSTLDFLAGS=-fuse-ld=bfd"
      ];

      kernel = import ./kernel {
        inherit pkgs llvm kbuildFlags;
        src = linux;
      };

      uboot = import ./u-boot {
        inherit pkgs;
        src = u-boot;
      };

      bringup = import ./bringup {
        inherit
          pkgs
          pkgsAarch64
          llvm
          kernel
          ;
      };

      kmake = pkgs.writeShellScriptBin "kmake" ''
        exec make ${
          lib.escapeShellArgs (
            lib.filter (flag: !lib.hasPrefix "O=" flag) kernel.makeFlags
            ++ [ "CC=ccache ${lib.getExe kernel.stdenv.cc.cc}" ]
          )
        } "$@"
      '';

    in
    {
      nixosModules.default = import ./modules/courbet { inherit kernel; };

      overlays.plasma-mobile = _final: prev: {
        kdePackages = prev.kdePackages.overrideScope (
          _kfinal: kprev: {
            plasma-mobile = kprev.plasma-mobile.overrideAttrs (prevAttrs: {
              patches = (prevAttrs.patches or [ ]) ++ [
                ./patches/plasma-mobile-actiondrawer-quicksettings.patch
                ./patches/plasma-mobile-flashlight-white-sysname.patch
              ];
            });
          }
        );
      };

      lib.mkBootImg =
        buildPkgs: system:
        buildPkgs.runCommand "boot.img" { } (
          (import ./bootimg.nix).fromSystem "${buildPkgs.android-tools}/bin/mkbootimg" system "$out"
        );

      packages.x86_64-linux = {
        inherit kernel;
        inherit (kernel) configfile;
        boot-img = bringup.bootImg;
        bringup-initramfs = bringup.initramfs;
        bringup-initramfs-bare = bringup.initramfsBare;
      }
      // lib.optionalAttrs (u-boot != null) {
        u-boot = uboot.uboot;
        u-boot-img = uboot.ubootImg;
      };

      devShells.x86_64-linux.kernel = pkgs.mkShell {
        packages = [
          kmake
          bringup.mkboot
          llvm.clang-unwrapped
          llvm.lld
          llvm.llvm
          pkgs.android-tools
          pkgs.bc
          pkgs.bison
          pkgs.ccache
          pkgs.cpio
          pkgs.dtc
          pkgs.flex
          pkgs.kmod
          pkgs.lz4
          pkgs.ncurses
          pkgs.perl
          pkgs.pkg-config
          pkgs.python3
        ];

        buildInputs = [
          pkgs.elfutils
          pkgs.openssl
          pkgs.zlib
        ];

        hardeningDisable = [ "all" ];

        env.CCACHE_DIR = "/mnt/scratch/ccache";
      };
    };
}
