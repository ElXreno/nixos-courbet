{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    mkOption
    types
    ;
  cfg = config.hardware.courbet.camera;
in
{
  options.hardware.courbet.camera = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Whether to enable libcamera and PipeWire camera stack.";
    };

    softIspMode = mkOption {
      type = types.enum [
        "cpu"
        "gpu"
      ];
      default = "cpu";
      description = "libcamera Software ISP debayer backend (cpu or gpu via EGL).";
    };
  };

  config = mkIf cfg.enable {
    environment = {
      systemPackages = with pkgs; [
        libcamera
        v4l-utils
      ];

      variables.LIBCAMERA_SOFTISP_MODE = cfg.softIspMode;
    };

    systemd.user.services = {
      pipewire.environment.LIBCAMERA_SOFTISP_MODE = cfg.softIspMode;
      wireplumber.environment.LIBCAMERA_SOFTISP_MODE = cfg.softIspMode;
    };

    services.udev.extraRules = ''
      SUBSYSTEM=="dma_heap", KERNEL=="system|linux,cma", GROUP="video", MODE="0660", TAG+="uaccess"
      KERNEL=="udmabuf", GROUP="video", MODE="0660", TAG+="uaccess"
    '';

    services.pipewire.wireplumber.extraConfig."51-courbet-camera" = {
      "monitor.v4l2.rules" = [
        {
          matches = [ { "api.v4l2.cap.driver" = "qcom-camss"; } ];
          actions.update-props = {
            "device.disabled" = true;
            "node.disabled" = true;
          };
        }
      ];
    };
  };
}
