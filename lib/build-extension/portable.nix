# PHP-specific parts of a portable cdylib. portable-rust handles the Cargo
# invocation, target toolchain, stripping, signing and ABI checks.
{
  lib,
  stdenv,
  writeShellScriptBin,
  portableRust,
  rustToolchainFor,
  zigLibclang,
  mkPhpHeaders,
}:

{
  php,
  target,
  threadSafety,
  ...
}:
assert lib.assertMsg (lib.elem threadSafety [
  "nts"
  "zts"
]) "buildRustPhpExtension: a target needs threadSafety = \"nts\" or \"zts\"";

let
  ztsSupport = threadSafety == "zts";
  darwin = target.os == "darwin";
  phpZtsSupport = (php.unwrapped or php).ztsSupport or false;
  headers = mkPhpHeaders { inherit php target ztsSupport; };
  # Keep per-target toolchain overrides from rustPhpPlatform.overrideScope.
  platform = portableRust.overrideScope (_: _: { rustToolchain = rustToolchainFor target; });
  nativeGlibc = stdenv.buildPlatform.rust.rustcTarget == target.rustTarget && target.libc == "glibc";
  # ext-php-rs asks xcrun for the build machine's SDK even for Linux targets.
  xcrunStub = writeShellScriptBin "xcrun" "exit 1";
in
{
  inherit headers threadSafety darwin;
  inherit (target) rustTarget sharedLibrary;
  cargoTripleDir = target.rustTarget;
  nativeBuildInputs = lib.optional stdenv.buildPlatform.isDarwin xcrunStub;
  setupEnv = {
    PHP = "${headers}/bin/php";
    PHP_CONFIG = "${headers}/bin/php-config";
    LIBCLANG_PATH = "${zigLibclang}/lib";
  };

  # Compose both extendMkDerivation layers on the same rustPlatform, keeping
  # finalAttrs live for overrideAttrs and mkExtensionInputs.
  extendDrvArgs =
    finalAttrs: args:
    let
      portable = platform.buildRustPackage.extendDrvArgs finalAttrs (args // { crateType = "cdylib"; });
    in
    portable
    // {
      # Use the setup hook for libclang so inputDerivation includes it.
      env =
        removeAttrs portable.env [ "LIBCLANG_PATH" ]
        // lib.optionalAttrs nativeGlibc {
          # aws-lc-sys runs a Zig-built compiler probe inside the Nix sandbox.
          # Give that executable Nix's loader. rustc ignores LDFLAGS.
          LDFLAGS = "-Wl,--dynamic-linker=${stdenv.cc.bintools.dynamicLinker}";
        }
        // args.env or { };
    };

  canLoadIntoPhp =
    stdenv.buildPlatform.canExecute stdenv.hostPlatform
    && target.system == stdenv.hostPlatform.system
    && (darwin || (target.libc == "musl") == stdenv.hostPlatform.isMusl)
    && ztsSupport == phpZtsSupport;
}
