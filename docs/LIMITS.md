# Known limits

- **Inference:** the demo uses a deterministic fixture. It proves real relay, harness, Hermes, LiteLLM and channel/tool wiring, not model quality or paid-provider compatibility.
- **Platform:** the VM and image archives are x86_64 Linux only. Other package outputs are exposed for evaluation, not tested on other architectures.
- **Outsider test:** no independent person has run the clean-clone instructions on a fresh machine yet. “Anyone can run” is therefore unproven.
- **Deployment:** no complete bootable production host, TLS/private-network automation, firewall policy, DNS, backups, monitoring or credential-manager integration is supplied.
- **Team behavior:** no real personas, memory migration, agent-to-agent collaboration, skills, workflow automation, exactly-once delivery or interrupted-work recovery is implemented.
- **Lifecycle:** no deferred idle restart coordinator, graceful fleet upgrade, relay migration or retention policy is supplied. First-start key generation is not a disaster-recovery system.
- **Security:** generated local owner keys mint agent-bound NIP-OA attestations; remote agents must receive externally provisioned attestation files. No owner private key is distributed to agents. Registry signatures and complete dependency/license scanning are not yet done.
- **Lineage:** canonical Turtle history is publication-unsafe and intentionally absent. Old Forge is not a verified complete archive, and no Forge implementation is claimed.
- **Review:** the code in this snapshot passed an independent review that ran the disposable-VM demo from a clean checkout, and the owner approved publication. That review did not cover a real model or provider, a production or multi-machine deployment, an outsider fresh-machine run, or full license and image provenance.
