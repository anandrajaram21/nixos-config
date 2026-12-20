{ inputs, pkgs, ... }:

{
  environment.systemPackages = [ inputs.wp-fast.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
