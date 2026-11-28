# Scope: Slack (every platform) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.slack ];
  allowedUnfreePackages = [ "slack" ];
}
