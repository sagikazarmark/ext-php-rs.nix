# Documented at mkPhpExtensionsOverlay in lib/flake-lib.nix (docs/functions.md).
{ lib, portableRustLib }:

{
  # buildRustPhpExtension's arguments (without php) for each extension, added by its name
  # (extensionName, as buildRustPhpExtension defaults it); or a function from
  # { pkgs, php, rustPhpPlatform } to an attribute set of extensions built against `php`.
  extensions,
  # The rustPhpPlatform to build them with, from the package set: nixpkgs' Rust by default.
  rustPhpPlatform ? pkgs: pkgs.callPackage ./. { inherit portableRustLib; },
}:

final: prev:
let
  platform = rustPhpPlatform final;
  extensionsFor =
    if lib.isFunction extensions then
      extensions
    else
      { php, rustPhpPlatform, ... }:
      lib.listToAttrs (
        map (
          args:
          lib.nameValuePair (args.extensionName or args.cargoPackage or args.pname) (
            rustPhpPlatform.buildRustPhpExtension (args // { inherit php; })
          )
        ) extensions
      );
  phps = lib.filter (name: builtins.match "php[0-9]*" name != null) (lib.attrNames prev);
  # php.override { packageOverrides } (nixpkgs' way) changes the PHP the wrapper is rebuilt from,
  # but not the wrapper's own package set: its overrideAttrs rebuilds the wrapper from that PHP,
  # with the same extensions enabled (and the same derivation).
  addExtensions =
    php:
    (php.override (old: {
      packageOverrides = lib.composeExtensions (old.packageOverrides or (_: _: { })) (
        phpFinal: phpPrev: {
          # The extensions of the PHP being built, with those of overlays before this one (their
          # packageOverrides, composed above), and these. Not `php.extensions`: those are built
          # against `php` as it is now, and a PHP overridden later (php.override { ztsSupport =
          # true; }, as frankenphp does) would get them instead of its own.
          extensions =
            phpPrev.extensions
            // extensionsFor {
              pkgs = final;
              # The PHP without extensions, which the one with them is built from.
              php = phpFinal.php.unwrapped;
              rustPhpPlatform = platform;
            };
        }
      );
    })).overrideAttrs
      (_: { });
in
lib.genAttrs phps (name: addExtensions prev.${name})
