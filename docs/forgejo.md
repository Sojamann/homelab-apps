# Forgejo

Issues, projects and GitHub pull mirrors. Rootless image from
`codeberg.org`. Secrets come from OpenBao through an ExternalSecret.

```mermaid
graph TD
  subgraph fj["ns: forgejo (PSS restricted)"]
    ES["ExternalSecret forgejo<br/>kv/forgejo/app"] --> SEC[["Secret forgejo<br/>ADMIN_PASSWORD, SECRET_KEY,<br/>OIDC_CLIENT_*"]]
    CM[["ConfigMap forgejo-env<br/>FORGEJO__* settings"]]
    SEC & CM --> SRV["Deployment forgejo<br/>Recreate - uid 1000<br/>init: setup.sh"]
    SRV --> SVC(["Service forgejo:3000"])
    PVC[/"PVC forgejo-data<br/>RWO - fast - 10Gi"/] -->|/var/lib/gitea| SRV
    RT["HTTPRoute forgejo<br/>git.&lt;app_domain&gt;"] -->|backendRef| SVC
    NP{{"CiliumNetworkPolicy forgejo"}} -.->|selects| SRV
  end

  RT -.->|parentRef| GW["Gateway lab<br/>ns gateway - platform layer"]
  SRV -.->|OIDC, via Gateway| PID["Pocket ID<br/>ns pocket-id"]
  SRV -.->|pull mirrors, toFQDNs| GH["github.com:443"]
  VMA["VMAgent<br/>ns monitoring"] -.->|/metrics| SVC

  classDef ext fill:#eee,stroke:#999,stroke-dasharray:3 3;
  class GW,PID,GH,VMA ext;
```

Why it looks like this:

- **Env, not a mounted `app.ini`:** the image's `docker-setup.sh` writes the
  `FORGEJO__*` variables into `app.ini` at every start, so git stays the only
  source. `SECRET_KEY` comes from OpenBao because Forgejo
  would otherwise generate it into the (ephemeral) `app.ini`. `INTERNAL_TOKEN`
  is left to that: it only covers calls inside the pod (git hooks to the
  server), so a fresh one per start is harmless.
- **Init container `setup.sh`:** the auth source and the break-glass user live
  in the db and have no env setting. The script uses the Forgejo CLI and is
  idempotent. Its ConfigMap has substitution disabled (shell `$`).
- **`fast`, one replica, `Recreate`:** SQLite.
- **Network policy:** in from the Gateway and VMAgent; out to kube-dns
  (through the DNS proxy, which `toFQDNs` needs), the Pocket ID pod on 1411,
  and `github.com:443`.
- **Probes hit `/api/healthz`.**

Login, agents, restore and updates: [Forgejo](../../docs/src/workloads/forgejo.md).
