{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkIf mkOption types;
  cfg = config.hardware.courbet.irqAffinity;
in
{
  options.hardware.courbet.irqAffinity.enable = mkOption {
    type = types.bool;
    default = true;
    description = "Whether to pin SM7150 peripheral IRQs to efficiency cores and disable irqbalance.";
  };

  config = mkIf cfg.enable {
    services.irqbalance.enable = false;

    systemd.services.courbet-irq-affinity = {
      description = "Spread SM7150 peripheral IRQs across efficiency cores";
      wantedBy = [ "multi-user.target" ];
      path = [
        pkgs.coreutils
        pkgs.gawk
      ];
      serviceConfig.Type = "oneshot";
      script = ''
        [ "$(nproc)" -ge 6 ] || exit 0

        pin_irq() {
          local irq="$1" cpu="$2"
          if [ -w "/proc/irq/$irq/smp_affinity_list" ]; then
            echo "$cpu" > "/proc/irq/$irq/smp_affinity_list" 2>/dev/null || true
          fi
        }

        pin_by_name() {
          local pattern="$1" cpu="$2"
          while read -r irq; do
            pin_irq "$irq" "$cpu"
          done < <(awk -v pat="$pattern" '$1 ~ /^[0-9]+:$/ && $0 ~ pat { sub(/:$/, "", $1); print $1 }' /proc/interrupts)
        }

        pin_dt_gic_spi() {
          local glob="$1" cpu="$2" f b0 b1 b2 b3 b4 b5 b6 b7 t s hwirq dir
          for f in $glob; do
            [ -r "$f" ] || continue
            read -r b0 b1 b2 b3 b4 b5 b6 b7 < <(od -An -tu1 -N8 "$f")
            [ -n "''${b7:-}" ] || continue
            t=$(( (b0 << 24) | (b1 << 16) | (b2 << 8) | b3 ))
            s=$(( (b4 << 24) | (b5 << 16) | (b6 << 8) | b7 ))
            [ "$t" -eq 0 ] || continue
            hwirq=$(( s + 32 ))
            for dir in /sys/kernel/irq/*; do
              [ -r "$dir/chip_name" ] && [ -r "$dir/hwirq" ] || continue
              if [ "$(cat "$dir/chip_name")" = "GICv3" ] && [ "$(cat "$dir/hwirq")" = "$hwirq" ]; then
                pin_irq "$(basename "$dir")" "$cpu"
              fi
            done
          done
        }

        pin_dt_gic_spi "/sys/firmware/devicetree/base/soc@0/display-subsystem@*/interrupts" 1
        pin_by_name "mdss|msm_drm" 1
        pin_by_name "gpu-irq" 2
        pin_dt_gic_spi "/sys/firmware/devicetree/base/soc@0/pinctrl@*/interrupts" 3
        pin_by_name "890000[.]spi|goodix" 3
        pin_by_name "ufshcd" 4
        pin_by_name "WLAN_CE|dwc3|glink-smem" 5
      '';
    };

    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="net", DRIVERS=="ath10k_snoc", TAG+="systemd", ENV{SYSTEMD_WANTS}+="courbet-irq-affinity.service"
    '';
  };
}
