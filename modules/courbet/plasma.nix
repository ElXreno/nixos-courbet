{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    getBin
    mkDefault
    mkIf
    mkOption
    types
    ;
  cfg = config.hardware.courbet.plasmaTuning;
in
{
  options.hardware.courbet.plasmaTuning.enable = mkOption {
    type = types.bool;
    default = true;
    description = "Whether to apply SM7150 uclamp floors and Turnip Vulkan RHI defaults for Plasma.";
  };

  config = mkIf (cfg.enable && config.services.desktopManager.plasma6.enable) {
    environment.sessionVariables.QSG_RHI_BACKEND = mkDefault "vulkan";

    systemd.user.units = {
      "plasma-kwin_wayland.service" = {
        overrideStrategy = "asDropin";
        text = ''
          [Service]
          CPUWeight=1000
          Environment=QSG_RHI_BACKEND=vulkan
          ExecStart=
          ExecStart=${pkgs.util-linux}/bin/uclampset -m 512 -- ${getBin pkgs.kdePackages.kwin}/bin/kwin_wayland_wrapper --xwayland
        '';
      };
      "plasma-plasmashell.service" = {
        overrideStrategy = "asDropin";
        text = ''
          [Service]
          CPUWeight=500
          Environment=QSG_RHI_BACKEND=vulkan
          ExecStart=
          ExecStart=${pkgs.util-linux}/bin/uclampset -m 512 -- ${getBin pkgs.kdePackages.plasma-workspace}/bin/plasmashell --no-respawn
        '';
      };
      "plasma-powerdevil.service" = {
        overrideStrategy = "asDropin";
        text = ''
          [Service]
          ExecStart=
          ExecStart=${pkgs.util-linux}/bin/uclampset -m 200 -- ${pkgs.kdePackages.powerdevil}/libexec/org_kde_powerdevil
        '';
      };
    };
  };
}
