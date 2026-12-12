# Buzz ACP bridge -> an ACP-compatible harness. The default harness is the
# unmodified Buzz native agent; Goose/Codex/Claude adapters can replace it.
{
  config,
  lib,
  pkgs,
  agentTeam,
  ...
}:
let
  cfg = config.services.agent-team.harness;
  agentOptions = { name, ... }: {
    options = {
      displayName = lib.mkOption {
        type = lib.types.str;
        default = name;
      };
      command = lib.mkOption {
        type = lib.types.str;
        default = "buzz-agent";
        description = "ACP harness executable; buzz-agent is included in the pinned Buzz package.";
      };
      args = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      model = lib.mkOption {
        type = lib.types.str;
        default = config.services.agent-team.model-gateway.model;
      };
      modelBaseUrl = lib.mkOption {
        type = lib.types.str;
        default = "http://127.0.0.1:${toString config.services.agent-team.model-gateway.port}/v1";
      };
      systemPrompt = lib.mkOption {
        type = lib.types.lines;
        default = "You are a small synthetic team member. Reply clearly through your Buzz tools.";
      };
      extraPackages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
      };
      environmentFiles = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Additional non-secret environment files; do not use Nix store paths.";
      };
    };
  };
  mkAgent =
    name: agent:
    let
      user = "agent-team-${name}";
      home = "/var/lib/agent-team/agents/${name}";
      key = "${cfg.keyDir}/${name}.env";
      runtimeDir = "/run/agent-team-harness/${name}";
      runtimeEnv = "${runtimeDir}/agent.env";
      prepare = pkgs.writeShellScript "agent-team-harness-${name}-environment" ''
        set -eu
        export PATH=${
          lib.makeBinPath [
            agentTeam.buzzPackage
            pkgs.coreutils
          ]
        }
        umask 0077
        install -d -m 0711 ${runtimeDir}
        ${lib.optionalString (cfg.ownerPrivateKeyFile != null) ''
          # The generated local owner key is read only by this root preparer.
          # The agent receives its own key and agent-bound public attestation.
          # A shell file is used rather than LoadCredential: it must be sourced
          # after service EnvironmentFiles and forwarded to ACP's MCP children.
          ${agentTeam.nipOaPackage}/bin/agent-team-nip-oa \
            ${cfg.ownerPrivateKeyFile} ${cfg.publicKeyFile name} ${runtimeDir}/auth.env
        ''}
        {
          cat ${key}
          printf 'BUZZ_ACP_AGENT_OWNER=%s\n' "$(cat ${cfg.ownerPubkeyFile})"
          cat ${if cfg.ownerPrivateKeyFile != null then "${runtimeDir}/auth.env" else cfg.authTagFile name}
        } > ${runtimeDir}/agent.env.new
        chown ${user}:${user} ${runtimeDir}/agent.env.new
        chmod 0600 ${runtimeDir}/agent.env.new
        mv ${runtimeDir}/agent.env.new ${runtimeEnv}
        # Bootstrap the profile with the same attestation. On a delegated relay
        # this materializes agent->owner before ACP connects or posts a metric.
        set -a
        . ${runtimeEnv}
        set +a
        export BUZZ_RELAY_URL=${cfg.relayUrl}
        buzz --format compact users set-profile --name ${lib.escapeShellArg agent.displayName} \
          --about 'Synthetic agent; generated at runtime' >/dev/null
      '';
    in
    {
      users.groups.${user} = { };
      users.users.${user} = {
        isSystemUser = true;
        group = user;
        home = home;
        description = "Synthetic Buzz agent ${name}";
      };
      systemd.tmpfiles.rules = [
        "d /run/agent-team-harness 0711 root root -"
        "d /var/lib/agent-team/agents 0711 root root -"
        "d ${home} 0700 ${user} ${user} -"
        "d ${home}/work 0700 ${user} ${user} -"
      ];
      systemd.services."agent-team-harness-${name}" = {
        description = "Buzz ACP harness ${name}";
        wantedBy = [ "multi-user.target" ];
        after =
          lib.optionals config.services.agent-team.relay.enable [ "agent-team-identities.service" ]
          ++ lib.optionals config.services.agent-team.model-gateway.enable [
            "agent-team-gateway-env.service"
          ]
          ++ [ "network-online.target" ];
        requires =
          lib.optionals config.services.agent-team.relay.enable [ "agent-team-identities.service" ]
          ++ lib.optionals config.services.agent-team.model-gateway.enable [
            "agent-team-gateway-env.service"
          ];
        wants = [ "network-online.target" ];
        path = [
          agentTeam.buzzPackage
          pkgs.bash
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.git
          pkgs.jujutsu
          pkgs.ripgrep
        ]
        ++ agent.extraPackages;
        environment = {
          HOME = home;
          BUZZ_RELAY_URL = cfg.relayUrl;
          BUZZ_ACP_AGENT_COMMAND = agent.command;
          BUZZ_ACP_AGENT_ARGS = lib.concatStringsSep "," agent.args;
          BUZZ_ACP_DISPLAY_NAME = agent.displayName;
          BUZZ_ACP_RESPOND_TO = "owner-only";
          BUZZ_ACP_SESSION_POLICY = "thread";
          BUZZ_ACP_MULTIPLE_EVENT_HANDLING = "steer";
          BUZZ_ACP_MCP_COMMAND = "${agentTeam.buzzPackage}/bin/buzz-dev-mcp";
          BUZZ_AGENT_MAX_ROUNDS = "6";
          BUZZ_AGENT_PROVIDER = "openai";
          OPENAI_COMPAT_MODEL = agent.model;
          OPENAI_COMPAT_BASE_URL = agent.modelBaseUrl;
          BUZZ_AGENT_SYSTEM_PROMPT = agent.systemPrompt;
          BUZZ_AGENT_REQUIRE_REPLY = "1";
          RUST_LOG = "buzz_acp=info";
        };
        serviceConfig = {
          User = user;
          Group = user;
          WorkingDirectory = "${home}/work";
          # BUZZ_PRIVATE_KEY and BUZZ_AUTH_TAG enter only through the
          # root-prepared runtime file, after all service EnvironmentFiles.
          EnvironmentFile = [
            config.services.agent-team.model-gateway.clientEnvironmentFile
          ]
          ++ agent.environmentFiles;
          ExecStartPre = [ "+${prepare}" ];
          ExecStart = pkgs.writeShellScript "agent-team-harness-${name}" ''
            set -a
            . ${runtimeEnv}
            set +a
            exec ${agentTeam.buzzPackage}/bin/buzz-acp
          '';
          Restart = "always";
          RestartSec = 10;
          UMask = "0077";
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ home ];
          PrivateTmp = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
          MemoryMax = "2G";
          TasksMax = 256;
        };
      };
    };
  agents = lib.mapAttrsToList mkAgent cfg.agents;
in
{
  options.services.agent-team.harness = {
    enable = lib.mkEnableOption "Buzz ACP agent harnesses";
    relayUrl = lib.mkOption {
      type = lib.types.str;
      default = config.services.agent-team.relay.publicUrl;
    };
    keyDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.services.agent-team.relay.stateDir}/keys";
    };
    ownerPubkeyFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.services.agent-team.relay.stateDir}/keys/owner.pub";
    };
    ownerPrivateKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional generated local owner.env, used by root to mint each agent's NIP-OA tag. Never an external owner's key or a Nix store path.";
    };
    publicKeyFile = lib.mkOption {
      type = lib.types.functionTo lib.types.str;
      default = name: "${cfg.keyDir}/${name}.pub";
      description = "Function returning an agent public-key file for local NIP-OA minting.";
    };
    authTagFile = lib.mkOption {
      type = lib.types.functionTo lib.types.str;
      default = name: "${cfg.keyDir}/${name}-auth.env";
      example = lib.literalExpression ''name: "/var/lib/agent-team/secrets/''${name}-auth.env"'';
      description = "Function returning the root-only, owner-signed BUZZ_AUTH_TAG environment file for each agent; used when no local owner key is configured.";
    };
    agents = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule agentOptions);
      default = { };
    };
  };
  config = lib.mkIf cfg.enable {
    assertions =
      map (name: {
        assertion = builtins.match "[a-z][a-z0-9-]*" name != null;
        message = "Harness name '${name}' must be lowercase DNS-style and safe for a Unix identity.";
      }) (lib.attrNames cfg.agents)
      ++ [
        {
          assertion =
            config.services.agent-team.relay.enable
            -> lib.all (
              name:
              lib.elem name (
                config.services.agent-team.relay.identities ++ config.services.agent-team.relay.delegatedIdentities
              )
            ) (lib.attrNames cfg.agents);
          message = "With a local relay, every harness identity must appear in relay.identities or relay.delegatedIdentities; remote hosts provision their own key files.";
        }
      ]
      ++ lib.optionals (cfg.agents != { } && cfg.ownerPrivateKeyFile == null) [
        {
          assertion = lib.all (name: builtins.isString (cfg.authTagFile name)) (lib.attrNames cfg.agents);
          message = "harness.authTagFile must return a path string for every externally owned agent.";
        }
      ];
    users.groups = lib.mkMerge (map (x: x.users.groups) agents);
    users.users = lib.mkMerge (map (x: x.users.users) agents);
    systemd.tmpfiles.rules = lib.concatMap (x: x.systemd.tmpfiles.rules) agents;
    systemd.services = lib.mkMerge (map (x: x.systemd.services) agents);
  };
}
