# Scope: BetterDisplay (macOS) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.betterdisplay ];
  allowedUnfreePackages = [ "betterdisplay" ];
}
