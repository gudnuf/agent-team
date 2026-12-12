{ pkgs }:
pkgs.writers.writePython3Bin "agent-team-nip-oa" {
  libraries = [ pkgs.python3Packages.coincurve ];
} ./nip-oa.py
