{
  config,
  lib,
  pkgs,
  ...
}:
let
  bootimg = import ../../bootimg.nix;
  cfg = config.hardware.courbet;

  partition = ''
    partition() {
      for u in /sys/class/block/*/uevent; do
        if grep -qx "PARTNAME=$1" "$u"; then
          echo "/dev/$(basename "$(dirname "$u")")"
          return
        fi
      done
      echo "partition $1 not found" >&2
      return 1
    }
  '';
in
{
  options.hardware.courbet.bootloader = lib.mkOption {
    type = lib.types.enum [
      "bootimg"
      "uboot-extlinux"
    ];
    default = "bootimg";
    description = "Bootloader mode for courbet: direct Android boot.img or U-Boot with extlinux menu on /boot.";
  };

  config = lib.mkMerge [
    {
      boot.loader.grub.enable = false;
      system.boot.loader.kernelFile = "Image.gz";
      hardware.deviceTree = {
        enable = true;
        name = bootimg.dtb;
      };
    }

    (lib.mkIf (cfg.bootloader == "bootimg") {
      boot.loader.external = {
        enable = true;
        installHook = pkgs.writeShellScript "install-courbet-bootimg" ''
          set -euo pipefail
          export PATH=${
            lib.makeBinPath [
              pkgs.coreutils
              pkgs.diffutils
              pkgs.gnugrep
            ]
          }
          ${partition}
          img=$(mktemp)
          trap 'rm -f "$img"' EXIT
          ${bootimg.fromSystem "${pkgs.android-tools}/bin/mkbootimg" "$1" "$img"}
          dev=$(partition boot)
          if ! cmp -s -n "$(stat -c %s "$img")" "$img" "$dev"; then
            dd if="$img" of="$dev" bs=4M conv=fsync status=none
          fi
        '';
      };
    })

    (lib.mkIf (cfg.bootloader == "uboot-extlinux") {
      boot.loader = {
        timeout = lib.mkDefault 2;
        generic-extlinux-compatible = {
          enable = true;
          configurationLimit = lib.mkDefault 20;
        };
      };
    })
  ];
}
