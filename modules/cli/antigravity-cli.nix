# Scope: Antigravity CLI (every platform) | Used by: mercury, saturn
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.antigravity-cli ];
  allowedUnfreePackages = [ "antigravity-cli" ];
}
