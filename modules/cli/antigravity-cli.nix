# Scope: Antigravity CLI (every platform) | Used by: mercury, saturn, uranus
{ lib, pkgs, ... }:

let
  # nixpkgs still ships 1.5.21; T3 Code needs `agy usage` (1.5.22+) to show
  # limits. Sources come from
  # https://storage.googleapis.com/antigravity-public/antigravity-cli/<version>/manifest.json
  # The override turns itself off once nixpkgs reaches this version.
  version = "1.5.24";
  base = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.24-5270640559783936";
  sources = {
    inherit version;
    platforms = {
      aarch64-darwin.libSystem = {
        url = "${base}/darwin-arm/cli_mac_arm64.tar.gz";
        hash = "sha512-XLF/1ZMuaG1xW4frSluQHY0jozUKrXMhD04eyO/c6QWKDSQBCEWY7s/qa9B0sO+sLFrodKVuo1UtSvlgkRl+KA==";
      };
      aarch64-linux = {
        glibc = {
          url = "${base}/linux-arm/cli_linux_arm64.tar.gz";
          hash = "sha512-U0nM7D17r8NsvdBiN6GQcXwk31cojLzCZjb+xLnS82b/czfMHGTFDgKK0lHeKkjhuDuqoGgvunkh5eMUmTYYbA==";
        };
        musl = {
          url = "${base}/linux-arm-musl/cli_linux_arm64_musl.tar.gz";
          hash = "sha512-xnuhtHyInXZhFulURujQY+pXVw0tw8EMFXEWuj4wb++5Oa4Jxo7+Yvk/1VzVD2GyMwZgfOqnMm5D0uYXF2eRJA==";
        };
      };
      x86_64-linux = {
        glibc = {
          url = "${base}/linux-x64/cli_linux_x64.tar.gz";
          hash = "sha512-ADZiiVedHjDmWouY//9Z7ek488L68LIWcB4sePDptxQGAmqT/O2GrsmHRuUvTFCc9/WiqWgx0EQd4fNNoeIP5A==";
        };
        musl = {
          url = "${base}/linux-x64-musl/cli_linux_x64_musl.tar.gz";
          hash = "sha512-2egr4rOW6ThXHwKkS8JGtroKx4oe2C7pL/nfEDqbCVL4W/Onshz6mFltfKeYEMZQjpLD/1JkZOJdLfkhdZZezQ==";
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
