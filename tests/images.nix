# linux/amd64 image archives pinned by registry index digest and NAR hash.
# The demo is intentionally x86_64-only; no hidden production registry state.
{ pkgs }:
let
  pull =
    imageName: imageDigest: outputHash: finalImageTag:
    pkgs.dockerTools.pullImage {
      inherit
        imageName
        imageDigest
        outputHash
        finalImageTag
        ;
      outputHashAlgo = "sha256";
      arch = "amd64";
    };
in
{
  buzz =
    pull "ghcr.io/block/buzz" "sha256:84f34c5b801192665b1a05939518d746f25184babf4d6e927d0de7e12e9c5674"
      "sha256-uZO+nekHrNItrfFbjGC3pwGax6x4EDwt9FY97Jfbqk0="
      "0.3.0";
  postgres =
    pull "postgres" "sha256:f9cf3e1f0066f0eb0c48707d864f0ac5941e9ff454a072077d97a4d278d07d73"
      "sha256-nuVKnjoAjynB+Hl9rvSBcgD5z1SsBd8E+BjElJwWgio="
      "17-alpine";
  redis =
    pull "redis" "sha256:7f7d30b7fdd09467bac58198a1f166dd69789d348d4fe859cccb20e0cf287fbe"
      "sha256-ZDwb0Vk6c4oZvRY0lof+nRA+Jfk2LPH1SfPsK3UfjlA="
      "7-alpine";
  silo =
    pull "pgsty/silo" "sha256:635197cb9f36d01bee221d34d1c7d7960f6a95c48b0b6c01d99cd13bdae51a46"
      "sha256-guhlq7wWpXtEsueL1wsxsxHmEwVC3f3EnMOCyDVSKYU="
      "RELEASE.2026-09-16T00-00-00Z";
  mc =
    pull "pgsty/mc" "sha256:cfc83108c3abb371f8fb84d99c1fdc88f8c237e022409b0081fb7c0a3be634dd"
      "sha256-EY8yjXPsukrCI9xE/aPK3qjkd0mzYkGbbXcJKBRsZps="
      "RELEASE.2026-09-16T00-00-00Z";
}
