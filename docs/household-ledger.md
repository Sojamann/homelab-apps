# Household ledger

The household's shared expenses and balances. Image
`registry.<app_domain>/household-ledger` from [zot](./zot.md), which allows
anonymous pulls, so there is no pull secret. The Pocket ID client comes from
OpenBao through an ExternalSecret.

```mermaid
graph TD
  subgraph hl["ns: household-ledger (PSS restricted)"]
    ES["ExternalSecret household-ledger<br/>kv/household-ledger/app"] -->|OIDC_CLIENT_ID/SECRET| SRV
    SRV["Deployment household-ledger<br/>Recreate - uid 1000"]
    SRV --> SVC(["Service household-ledger:3000"])
    PVC[/"PVC household-ledger-data<br/>RWX - bulk - 1Gi label"/] -->|/data| SRV
    RT["HTTPRoute household-ledger<br/>ledger.&lt;app_domain&gt;"] -->|backendRef| SVC
    NP{{"CiliumNetworkPolicy household-ledger"}} -.->|selects| SRV
  end

  RT -.->|parentRef| GW["Gateway lab<br/>ns gateway - platform layer"]
  SRV -.->|OIDC, via Gateway| PID["Pocket ID<br/>ns pocket-id"]

  classDef ext fill:#eee,stroke:#999,stroke-dasharray:3 3;
  class GW,PID ext;
```

Why it looks like this:

- **`bulk`, one replica, `Recreate`:** as the
  [supplement tracker](./supplement-tracker.md) -- `/data` holds only the
  SQLite db, which holds on NFS only with one pod on one node over NFSv4.1.
- **Network policy:** in from the Gateway on 3000; out to kube-dns and the
  Pocket ID pod on 1411 only.
- **Namespace enforces Pod Security `restricted`.**
- **Probes hit `/healthz`**, which runs a query.

Login, restore and updates:
[Household ledger](../../docs/src/workloads/household-ledger.md).
