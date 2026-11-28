# Scope: Spotify (every platform) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.spotify ];
  allowedUnfreePackages = [ "spotify" ];
}
