# Scope: Zoom (every platform) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.zoom-us ];
  allowedUnfreePackages = [ "zoom" ];
}
