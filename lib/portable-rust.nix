# Non-flake callers use the flake's pin. Native builds don't need to fetch it.
{ lib }:
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  inherit (lock.nodes.${lock.nodes.root.inputs.portable-rust}.locked)
    owner
    repo
    rev
    narHash
    ;
  src = builtins.fetchTarball {
    url = "https://github.com/${owner}/${repo}/archive/${rev}.tar.gz";
    sha256 = narHash;
  };
in
import (src + "/lib/flake-lib.nix") { inherit lib; }
