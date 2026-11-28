# Scope: Obsidian (every platform) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.obsidian ];
  allowedUnfreePackages = [ "obsidian" ];
}
