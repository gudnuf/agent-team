"""Mint a shell-safe NIP-OA owner attestation without exposing a private key.

Only an agent-bound public attestation is written. The owner private key is
read from a root-owned file and never appears in a command-line argument.
"""

import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import sys
import tempfile

from coincurve import PrivateKey, PublicKeyXOnly

HEX_64 = re.compile(r"[0-9a-f]{64}\Z")


def mint(owner_secret, agent_pubkey):
    """Return an agent-bound, unrestricted-kind NIP-OA JSON auth tag."""
    if not HEX_64.fullmatch(agent_pubkey):
        raise ValueError(
            "agent public key must be 64 lowercase hex characters"
        )
    if len(owner_secret) != 32:
        raise ValueError("owner private key must be 32 bytes")
    owner = PrivateKey(owner_secret)
    owner_pubkey = owner.public_key_xonly.format().hex()
    if owner_pubkey == agent_pubkey:
        raise ValueError("owner and agent identities must differ")
    conditions = ""
    preimage = f"nostr:agent-auth:{agent_pubkey}:{conditions}".encode("ascii")
    digest = hashlib.sha256(preimage).digest()
    signature = owner.sign_schnorr(digest)
    # This complements the real relay acceptance; it does not replace it.
    assert PublicKeyXOnly(bytes.fromhex(owner_pubkey)).verify(
        signature, digest
    )
    return json.dumps(
        ["auth", owner_pubkey, conditions, signature.hex()],
        separators=(",", ":"),
    )


def read_owner_secret(path):
    values = []
    for line in path.read_text().splitlines():
        if line.startswith("BUZZ_PRIVATE_KEY="):
            value = line.removeprefix("BUZZ_PRIVATE_KEY=")
            if not HEX_64.fullmatch(value):
                raise ValueError(
                    "BUZZ_PRIVATE_KEY must be 64 lowercase hex characters"
                )
            values.append(value)
    if len(values) != 1:
        raise ValueError(
            "owner env must contain exactly one BUZZ_PRIVATE_KEY assignment"
        )
    return bytes.fromhex(values[0])


def environment(tag):
    """Quote compact JSON for both systemd EnvironmentFile and POSIX shell."""
    return f"BUZZ_AUTH_TAG={shlex.quote(tag)}\n"


def selftest():
    # A public protocol vector, not a runtime identity.
    owner = bytes.fromhex("00" * 31 + "01")
    agent = "c6047f9441ed7d6d3045406e95c07cd85c778e4b8cef3ca7abac09b95c709ee5"
    conditions = "kind=1&created_at<1713957000"
    digest = hashlib.sha256(
        f"nostr:agent-auth:{agent}:{conditions}".encode("ascii")
    ).digest()
    assert (
        digest.hex()
        == "08cdecd55af4c28d3801fd69615dcf5cc04fab3bc134b38a840bf157197069a6"
    )
    expected = bytes.fromhex(
        "8b7df2575caf0a108374f8471722b233c53f9ff827a8b0f91861966c3b9dd"
        "5cb2e189eae9f49d72187674c2f5bd244145e10ff86c9f257ffe65a1ee5f108b369"
    )
    public_key = PrivateKey(owner).public_key_xonly
    assert (
        public_key.format().hex()
        == "79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798"
    )
    assert public_key.verify(expected, digest)
    signature = PrivateKey(owner).sign_schnorr(digest)
    assert PublicKeyXOnly(bytes.fromhex(public_key.format().hex())).verify(
        signature, digest
    )
    tag = mint(owner, agent)
    assert shlex.split(environment(tag).strip()) == ["BUZZ_AUTH_TAG=" + tag]
    print("NIP-OA protocol vector, fresh signature and shell quoting PASS")


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "selftest":
        selftest()
        return
    if len(sys.argv) != 4:
        raise SystemExit(
            "usage: agent-team-nip-oa selftest | "
            "OWNER.env AGENT.pub OUTPUT-auth.env"
        )
    owner_file, agent_file, output_file = map(Path, sys.argv[1:])
    if output_file.resolve() in (owner_file.resolve(), agent_file.resolve()):
        raise SystemExit("refusing to overwrite an identity input")
    agent_pubkey = agent_file.read_text().strip()
    tag = mint(read_owner_secret(owner_file), agent_pubkey)
    fd, temporary = tempfile.mkstemp(prefix=".nip-oa-", dir=output_file.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            stream.write(environment(tag))
        os.chmod(temporary, 0o600)
        os.replace(temporary, output_file)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


if __name__ == "__main__":
    main()
