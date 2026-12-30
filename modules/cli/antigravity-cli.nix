{ lib, pkgs, ... }:

let
  # Newer than the locked nixpkgs; ignored once nixpkgs catches up.
  version = "1.6.6";
  base = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.6-5246849309868032";
  sources = {
    inherit version;
    platforms = {
      aarch64-darwin.libSystem = {
        url = "${base}/darwin-arm/cli_mac_arm64.tar.gz";
        hash = "sha512-ZkFxo5SXTK0/4GjMe7OziFr+Lk+vO7ZfHzwpa50tdkqYTXY8XXkgrRB+vTCkn5/lh2EiK40NW8nDgxXy62mvTA==";
      };
      aarch64-linux = {
        glibc = {
          url = "${base}/linux-arm/cli_linux_arm64.tar.gz";
          hash = "sha512-ytvCCpQEPn/X0MVEG9uY+FRRcej5qk9s1oZWJ44S1qmxhTko4m4zQTO9bw7PJaqnRiLy92lg7pLzCMNC5kjpAA==";
        };
      };
      x86_64-linux = {
        glibc = {
          url = "${base}/linux-x64/cli_linux_x64.tar.gz";
          hash = "sha512-wJS8JvKOX+GAitncaDYssePTuqAt28dDHaha7naiQIh1Vss09BKBDMlThRsy5cuWZwE3ldV0sbz7tjfIn0nJag==";
        };
      };
    };
  };
  antigravity-cli =
    if lib.versionOlder pkgs.antigravity-cli.version version then
      pkgs.antigravity-cli.overrideAttrs (old: {
        passthru = old.passthru // {
          inherit sources;
        };
      })
    else
      pkgs.antigravity-cli;
in
{
  environment.systemPackages = [ antigravity-cli ];
  allowedUnfreePackages = [ "antigravity-cli" ];
}
