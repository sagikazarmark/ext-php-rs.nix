# PIE names CPUs as php_uname('m') does. Keep pieArch on both presets and
# custom targets, with the triples and ABI floors supplied by portable-rust.
{ portableRustLib }:
let
  forPie =
    target:
    target
    // {
      pieArch = if target.arch == "aarch64" then "arm64" else target.arch;
    };
in
{
  mkTarget = args: forPie (portableRustLib.mkTarget args);
  targets = builtins.mapAttrs (_: forPie) portableRustLib.targets;
}
