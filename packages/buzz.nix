# Unmodified Buzz release: CLI, relay admin, ACP bridge, native agent and tools.
{
  lib,
  pkgs,
  buzz,
}:
pkgs.rustPlatform.buildRustPackage {
  pname = "agent-team-buzz";
  version = "0.3.0";
  src = buzz;
  cargoLock = {
    lockFile = "${buzz}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };
  cargoBuildFlags = [
    "-p"
    "buzz-acp"
    "-p"
    "buzz-cli"
    "-p"
    "buzz-agent"
    "-p"
    "buzz-dev-mcp"
    "-p"
    "buzz-admin"
  ];
  # The disposable end-to-end test exercises the built executables. The full
  # upstream Rust suite includes database/relay integration and is not run here.
  doCheck = false;
  nativeBuildInputs = with pkgs; [
    pkg-config
    cmake
    perl
    protobuf
  ];
  buildInputs = [ pkgs.openssl ];
  env.OPENSSL_NO_VENDOR = "1";
  meta = {
    description = "Buzz CLI, agent harnesses and administration tools";
    homepage = "https://github.com/block/buzz";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
  };
}
