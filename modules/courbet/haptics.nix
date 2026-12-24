{
  config,
  lib,
  pkgs,
  ...
}:
let
  feedbackTheme = pkgs.writeTextDir "share/feedbackd/themes/xiaomi,courbet.json" (
    builtins.toJSON {
      name = "$device";
      parent-name = "default";
      profiles = [
        {
          name = "quiet";
          feedbacks = [
            {
              event-name = "notification-new-generic";
              type = "VibraPattern";
              magnitudes = [
                0.45
                0.0
                0.45
              ];
              durations = [
                40
                200
                40
              ];
            }
            {
              event-name = "key-pressed";
              type = "VibraPattern";
              magnitudes = [ 0.45 ];
              durations = [ 25 ];
            }
            {
              event-name = "key-released";
              type = "VibraPattern";
              magnitudes = [ 0.45 ];
              durations = [ 25 ];
            }
            {
              event-name = "button-pressed";
              type = "VibraPattern";
              magnitudes = [ 0.45 ];
              durations = [ 25 ];
            }
            {
              event-name = "button-released";
              type = "VibraPattern";
              magnitudes = [ 0.45 ];
              durations = [ 25 ];
            }
          ];
        }
      ];
    }
  );
in
{
  config = lib.mkIf config.programs.feedbackd.enable {
    environment.systemPackages = [ feedbackTheme ];
  };
}
