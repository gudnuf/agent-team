# Private Buzz relay plus first-start identities. Secrets never enter the Nix store.
{
  config,
  lib,
  pkgs,
  agentTeam,
  ...
}:
let
  cfg = config.services.agent-team.relay;
  backend = config.virtualisation.oci-containers.backend;
  runtime = "${config.virtualisation.${backend}.package}/bin/${backend}";
  network = "agent-team-buzz";
  unit = name: "${backend}-agent-team-${name}.service";
  locked = [
    "--network=${network}"
    "--cap-drop=ALL"
    "--security-opt=no-new-privileges"
  ];
  containerUser = "${toString cfg.uid}:${toString cfg.uid}";
  keyScript = name: ''
    if [ ! -s ${cfg.stateDir}/keys/${name}.env ]; then
      out=$(buzz-admin generate-key </dev/null)
      pub=$(printf '%s\n' "$out" | awk '/^Public key:/ {print $3}')
      sec=$(printf '%s\n' "$out" | awk '/^Secret key:/ {print $3}')
      [ ''${#pub} -eq 64 ] && [ ''${#sec} -eq 64 ] || {
        echo "could not parse generated key" >&2; exit 1;
      }
      printf '%s\n' "$pub" > ${cfg.stateDir}/keys/${name}.pub
      printf 'BUZZ_PRIVATE_KEY=%s\n' "$sec" > ${cfg.stateDir}/keys/${name}.env
    fi
  '';
  orderedContainers =
    lib.genAttrs
      (map (name: "${backend}-agent-team-${name}") [
        "postgres"
        "redis"
        "silo"
        "relay"
      ])
      (_: {
        after = [
          "agent-team-relay-secrets.service"
          "agent-team-relay-network.service"
        ];
        requires = [
          "agent-team-relay-secrets.service"
          "agent-team-relay-network.service"
        ];
      });
in
{
  options.services.agent-team.relay = {
    enable = lib.mkEnableOption "a private Buzz relay";
    host = lib.mkOption {
      type = lib.types.str;
      default = "localhost";
      description = "Stable community hostname. Changing it creates a new community.";
    };
    publicUrl = lib.mkOption {
      type = lib.types.str;
      default = "ws://localhost:${toString cfg.port}";
      example = "wss://buzz.private.example";
    };
    publicBaseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://localhost:${toString cfg.port}";
      example = "https://buzz.private.example";
    };
    ownerPubkey = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[0-9a-f]{64}");
      default = null;
      description = "Owner pubkey; null uses the generated local control identity.";
    };
    identities = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "coordinator" ];
      description = "Identities directly admitted as relay members.";
    };
    delegatedIdentities = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "assistant" ];
      description = "Identities admitted later through a NIP-OA owner tag, not pre-admitted directly.";
    };
    stateDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/agent-team/relay";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 3000;
    };
    healthPort = lib.mkOption {
      type = lib.types.port;
      default = 3001;
    };
    uid = lib.mkOption {
      type = lib.types.int;
      default = 3899;
    };
    allowTagOnlyImages = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
      description = "Permit local archives in the disposable test VM; production defaults stay digest-pinned.";
    };
    relayImage = lib.mkOption {
      type = lib.types.str;
      default = "ghcr.io/block/buzz:0.3.0@sha256:84f34c5b801192665b1a05939518d746f25184babf4d6e927d0de7e12e9c5674";
    };
    postgresImage = lib.mkOption {
      type = lib.types.str;
      default = "postgres:17-alpine@sha256:f9cf3e1f0066f0eb0c48707d864f0ac5941e9ff454a072077d97a4d278d07d73";
    };
    redisImage = lib.mkOption {
      type = lib.types.str;
      default = "redis:7-alpine@sha256:7f7d30b7fdd09467bac58198a1f166dd69789d348d4fe859cccb20e0cf287fbe";
    };
    siloImage = lib.mkOption {
      type = lib.types.str;
      default = "pgsty/silo:RELEASE.2026-09-16T00-00-00Z@sha256:635197cb9f36d01bee221d34d1c7d7960f6a95c48b0b6c01d99cd13bdae51a46";
    };
    mcImage = lib.mkOption {
      type = lib.types.str;
      default = "pgsty/mc:RELEASE.2026-09-16T00-00-00Z@sha256:cfc83108c3abb371f8fb84d99c1fdc88f8c237e022409b0081fb7c0a3be634dd";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.identities == lib.unique cfg.identities;
        message = "Agent identities must be unique.";
      }
      {
        assertion = cfg.delegatedIdentities == lib.unique cfg.delegatedIdentities;
        message = "Delegated identities must be unique.";
      }
      {
        assertion = lib.intersectLists cfg.identities cfg.delegatedIdentities == [ ];
        message = "An identity must be either directly admitted or owner-delegated, not both.";
      }
      {
        assertion = !(lib.elem "owner" (cfg.identities ++ cfg.delegatedIdentities));
        message = "The identity 'owner' is reserved.";
      }
      {
        assertion =
          cfg.allowTagOnlyImages
          || lib.all (image: builtins.match ".*@sha256:[0-9a-f]{64}" image != null) [
            cfg.relayImage
            cfg.postgresImage
            cfg.redisImage
            cfg.siloImage
            cfg.mcImage
          ];
        message = "All relay images must use immutable sha256 digests.";
      }
    ];
    users.groups.agent-team-relay.gid = cfg.uid;
    users.users.agent-team-relay = {
      isSystemUser = true;
      uid = cfg.uid;
      group = "agent-team-relay";
    };
    virtualisation.oci-containers.backend = lib.mkDefault "podman";
    systemd.tmpfiles.rules = [
      "d /var/lib/agent-team 0711 root root -"
      "d ${cfg.stateDir} 0700 root root -"
      "d ${cfg.stateDir}/secrets 0700 root root -"
      "d ${cfg.stateDir}/keys 0700 root root -"
      "d ${cfg.stateDir}/postgres 0700 70 70 -"
      "d ${cfg.stateDir}/redis 0700 999 1000 -"
      "d ${cfg.stateDir}/silo 0700 ${toString cfg.uid} ${toString cfg.uid} -"
      "d ${cfg.stateDir}/git 0700 ${toString cfg.uid} ${toString cfg.uid} -"
    ];
    systemd.services = orderedContainers // {
      agent-team-owner-key = {
        description = "Generate the local Buzz control key once";
        wantedBy = [ "multi-user.target" ];
        before = lib.optional (cfg.ownerPubkey == null) (unit "relay");
        requiredBy = lib.optional (cfg.ownerPubkey == null) (unit "relay");
        after = [ "systemd-tmpfiles-setup.service" ];
        path = [
          agentTeam.buzzPackage
          pkgs.coreutils
          pkgs.gawk
        ];
        environment.BUZZ_RELAY_URL = cfg.publicUrl;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
        };
        script =
          keyScript "owner"
          + lib.optionalString (cfg.ownerPubkey == null) ''
            printf 'RELAY_OWNER_PUBKEY=%s\n' "$(cat ${cfg.stateDir}/keys/owner.pub)" > ${cfg.stateDir}/keys/owner-relay.env
          '';
      };
      agent-team-relay-secrets = {
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-tmpfiles-setup.service" ];
        path = [
          pkgs.openssl
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
        };
        script = ''
          d=${cfg.stateDir}/secrets
          gen() { [ -s "$d/$1" ] || openssl rand -hex "$2" > "$d/$1"; }
          gen postgres-password 24; gen redis-password 24
          gen s3-access-key 12; gen s3-secret-key 24; gen relay-private-key 32
          pg=$(cat "$d/postgres-password"); rd=$(cat "$d/redis-password")
          printf 'POSTGRES_PASSWORD=%s\n' "$pg" > "$d/postgres.env"
          printf 'REDIS_PASSWORD=%s\n' "$rd" > "$d/redis.env"
          printf 'MINIO_ROOT_USER=%s\nMINIO_ROOT_PASSWORD=%s\n' \
            "$(cat "$d/s3-access-key")" "$(cat "$d/s3-secret-key")" > "$d/silo.env"
          {
            printf 'DATABASE_URL=postgres://buzz:%s@agent-team-postgres:5432/buzz\n' "$pg"
            printf 'REDIS_URL=redis://:%s@agent-team-redis:6379\n' "$rd"
            printf 'BUZZ_S3_ACCESS_KEY=%s\n' "$(cat "$d/s3-access-key")"
            printf 'BUZZ_S3_SECRET_KEY=%s\n' "$(cat "$d/s3-secret-key")"
            printf 'BUZZ_RELAY_PRIVATE_KEY=%s\n' "$(cat "$d/relay-private-key")"
          } > "$d/relay.env"
        '';
      };
      agent-team-relay-network = {
        wantedBy = [ "multi-user.target" ];
        after = [ "${backend}.service" ];
        requires = lib.optional (backend == "docker") "docker.service";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = "${runtime} network inspect ${network} >/dev/null 2>&1 || ${runtime} network create ${network}";
      };
      agent-team-bucket = {
        wantedBy = [ "multi-user.target" ];
        after = [ (unit "silo") ];
        requires = [ (unit "silo") ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          for i in $(seq 1 30); do
            if ${runtime} run --rm --network=${network} --env-file ${cfg.stateDir}/secrets/silo.env \
              --entrypoint /bin/sh ${cfg.mcImage} -euc '
                mc alias set local http://agent-team-silo:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD"
                mc mb --ignore-existing local/buzz-media
                mc anonymous set none local/buzz-media'; then exit 0; fi
            sleep 2
          done
          echo "object store did not become ready" >&2; exit 1
        '';
      };
      "${backend}-agent-team-relay" = {
        after = [ "agent-team-bucket.service" ];
        requires = [ "agent-team-bucket.service" ];
      };
      agent-team-identities = {
        description = "Generate and admit runtime Buzz identities";
        wantedBy = [ "multi-user.target" ];
        after = [
          (unit "relay")
          "systemd-tmpfiles-setup.service"
        ];
        requires = [ (unit "relay") ];
        path = [
          agentTeam.buzzPackage
          pkgs.coreutils
          pkgs.gawk
          pkgs.curl
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
        };
        script = ''
          for i in $(seq 1 60); do
            curl -fsS -o /dev/null http://127.0.0.1:${toString cfg.healthPort}/_readiness && break
            sleep 2
          done
          curl -fsS -o /dev/null http://127.0.0.1:${toString cfg.healthPort}/_readiness
          ${lib.concatMapStrings (name: ''
            if [ ! -s ${cfg.stateDir}/keys/${name}.env ]; then
              out=$(${runtime} exec -i agent-team-relay buzz-admin generate-key </dev/null)
              pub=$(printf '%s\n' "$out" | awk '/^Public key:/ {print $3}')
              sec=$(printf '%s\n' "$out" | awk '/^Secret key:/ {print $3}')
              [ ''${#pub} -eq 64 ] && [ ''${#sec} -eq 64 ] || { echo "could not parse key" >&2; exit 1; }
              printf '%s\n' "$pub" > ${cfg.stateDir}/keys/${name}.pub
              printf 'BUZZ_PRIVATE_KEY=%s\n' "$sec" > ${cfg.stateDir}/keys/${name}.env
            fi
            ${lib.optionalString (lib.elem name cfg.identities) ''
              ${runtime} exec -i agent-team-relay buzz-admin add-member \
                --pubkey "$(cat ${cfg.stateDir}/keys/${name}.pub)" --role member </dev/null
              # Directly admitted identities can publish their own profile now.
              set -a
              . ${cfg.stateDir}/keys/${name}.env
              set +a
              export BUZZ_RELAY_URL=${cfg.publicUrl}
              buzz --format compact users set-profile --name '${name}' \
                --about 'Synthetic agent; generated at runtime' >/dev/null
              unset BUZZ_PRIVATE_KEY
            ''}
            # Delegated identities publish their profile in the harness's root
            # preparation step, after minting their NIP-OA authorization.
          '') (cfg.identities ++ cfg.delegatedIdentities)}
        '';
      };
    };
    virtualisation.oci-containers.containers = {
      agent-team-postgres = {
        image = cfg.postgresImage;
        environment = {
          POSTGRES_DB = "buzz";
          POSTGRES_USER = "buzz";
          PGDATA = "/var/lib/postgresql/data/pgdata";
        };
        environmentFiles = [ "${cfg.stateDir}/secrets/postgres.env" ];
        volumes = [ "${cfg.stateDir}/postgres:/var/lib/postgresql/data" ];
        extraOptions = [
          "--network=${network}"
          "--security-opt=no-new-privileges"
        ];
      };
      agent-team-redis = {
        image = cfg.redisImage;
        entrypoint = "/bin/sh";
        cmd = [
          "-c"
          ''exec redis-server --appendonly yes --requirepass "$REDIS_PASSWORD"''
        ];
        environmentFiles = [ "${cfg.stateDir}/secrets/redis.env" ];
        volumes = [ "${cfg.stateDir}/redis:/data" ];
        user = "999:1000";
        extraOptions = locked;
      };
      agent-team-silo = {
        image = cfg.siloImage;
        cmd = [
          "server"
          "/data"
          "--console-address"
          ":9001"
        ];
        environmentFiles = [ "${cfg.stateDir}/secrets/silo.env" ];
        volumes = [ "${cfg.stateDir}/silo:/data" ];
        user = containerUser;
        extraOptions = locked;
      };
      agent-team-relay = {
        image = cfg.relayImage;
        dependsOn = [
          "agent-team-postgres"
          "agent-team-redis"
          "agent-team-silo"
        ];
        environment = {
          RELAY_URL = cfg.publicUrl;
          BUZZ_DOMAIN = cfg.host;
          BUZZ_MEDIA_BASE_URL = "${cfg.publicBaseUrl}/media";
          BUZZ_MEDIA_SERVER_DOMAIN = cfg.host;
          BUZZ_CORS_ORIGINS = cfg.publicBaseUrl;
          BUZZ_BIND_ADDR = "0.0.0.0:3000";
          BUZZ_HEALTH_PORT = "8080";
          BUZZ_METRICS_PORT = "9102";
          BUZZ_S3_ENDPOINT = "http://agent-team-silo:9000";
          BUZZ_S3_ADDRESSING_STYLE = "path";
          BUZZ_S3_BUCKET = "buzz-media";
          BUZZ_GIT_REPO_PATH = "/data/git";
          BUZZ_AUTO_MIGRATE = "true";
          BUZZ_REQUIRE_AUTH_TOKEN = "true";
          BUZZ_REQUIRE_RELAY_MEMBERSHIP = "true";
          BUZZ_ALLOW_NIP_OA_AUTH = "true";
          BUZZ_MULTI_COMMUNITY_RELAY = "false";
          BUZZ_PUSH_ENABLED = "false";
        }
        // lib.optionalAttrs (cfg.ownerPubkey != null) { RELAY_OWNER_PUBKEY = cfg.ownerPubkey; };
        environmentFiles = [
          "${cfg.stateDir}/secrets/relay.env"
        ]
        ++ lib.optional (cfg.ownerPubkey == null) "${cfg.stateDir}/keys/owner-relay.env";
        volumes = [ "${cfg.stateDir}/git:/data/git" ];
        ports = [
          "127.0.0.1:${toString cfg.port}:3000"
          "127.0.0.1:${toString cfg.healthPort}:8080"
        ];
        user = containerUser;
        extraOptions = locked;
      };
    };
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "agent-team-admin" ''
        exec ${runtime} exec -i agent-team-relay buzz-admin "$@"
      '')
    ];
  };
}
