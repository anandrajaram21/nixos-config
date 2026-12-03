# Scope: wpf, local WordPress sites with native PHP and MySQL (every platform) | Used by: mercury
{ inputs, pkgs, ... }:

{
  environment.systemPackages = [ inputs.wp-fast.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
