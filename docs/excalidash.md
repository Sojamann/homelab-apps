# ExcaliDash

Whiteboards (Excalidraw). A backend and an nginx frontend behind the Gateway,
SSO only through Pocket ID, the namespace fenced by Pod Security `restricted`
and a Cilium network policy.

```mermaid
graph TD
  subgraph ex["ns: excalidash - PSA restricted"]
    ES["ExternalSecret excalidash"] --> SEC[["Secret excalidash<br/>OIDC_CLIENT_*"]]
    FE["Deployment excalidash-frontend<br/>nginx-unprivileged - uid 101<br/>read-only root"]
    FSVC(["Service excalidash-frontend<br/>:8080"])
    BE["Deployment excalidash-backend<br/>Recreate - uid 1001 - read-only root<br/>init: copies /app/dist to an emptyDir"]
    BSVC(["Service excalidash-backend<br/>:8000"])
    FE --> FSVC
    BE --> BSVC
    FE -->|"/api/ (prefix stripped), /socket.io/"| BSVC
    SEC -->|envFrom| BE
    DATA[/"PVC excalidash-data<br/>RWO - fast - 1Gi"/] -->|/app/prisma| BE
    HR["HTTPRoute excalidash<br/>draw.&lt;app_domain&gt;"] -->|":8080, everything"| FSVC
    CNP{{"CiliumNetworkPolicy x2<br/>allow-list, ingress + egress"}}
  end

  HR -.->|parentRef| GW["Gateway lab<br/>platform layer"]
  BAO["OpenBao<br/>kv/excalidash/app"] -.->|ClusterSecretStore openbao| ES
  BE -.->|"OIDC, :443 via 10.212.4.200"| PID["Pocket ID<br/>login.&lt;app_domain&gt;"]
  DATA -.-> SNAP["NAS<br/>fast/k8s-csi/vols<br/>hourly + daily snapshots"]

  classDef ext fill:#eee,stroke:#999,stroke-dasharray:3 3;
  class GW,BAO,PID,SNAP ext;
```

Why it looks like this:

- **One route, to the frontend.** Upstream's nginx already proxies `/api/`
  (stripping the prefix) and `/socket.io/` to `BACKEND_URL`
  (`excalidash-backend:8000`); a path split at the Gateway would break the API.
- **One volume.** `excalidash-data` (the SQLite db) is on `fast`, mounted at
  `/app/prisma`. No app-native backups.
- **Read-only roots, with an init container.** The backend entrypoint
  (`set -e`) replaces `/app/dist/generated` and `chmod`s `/app/uploads`
  inside the image. An emptyDir mounted *on* either would fail (`rm -rf` of a
  mountpoint is EBUSY; chmod of a kubelet-owned directory is EPERM), so the
  init container copies `/app/dist` into an emptyDir as uid 1001 and
  pre-creates `uploads/` there; both are mounted as subPaths. `/tmp` is an
  emptyDir in both pods.
- **Frontend `ip_unprivileged_port_start=0`.** Upstream's nginx.conf also
  listens on :80, which needs it with every capability dropped.
- **`TRUST_PROXY=true`.** Two proxies in front (Envoy, nginx); without it the
  app sees http, and OIDC redirects and secure cookies break.
- **No outbound calls but Pocket ID**: `UPDATE_CHECK_OUTBOUND=false` (GitHub
  release check) and `CHECKPOINT_DISABLE=1` (Prisma telemetry).
- **Pinned tags**, both images on the same release; Renovate bumps them in
  one grouped PR.
- **Network policy** (`networkpolicy.yaml`): the first per-app policy in the
  lab. Design and the untested Pocket ID rule:
  [Networking](../../docs/src/networking.md#app-network-policies).

Pocket ID client, users, restore, tests: [ExcaliDash](../../docs/src/workloads/excalidash.md).
