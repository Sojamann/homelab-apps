# Beanie

How many coffees are left in the bean container. Image
`registry.<app_domain>/beanie` from [zot](./zot.md), which allows anonymous
pulls, so there is no pull secret. No secrets, so no ExternalSecret.

```mermaid
graph TD
  subgraph bn["ns: beanie"]
    SRV["Deployment beanie<br/>Recreate - uid 1000"]
    SRV --> SVC(["Service beanie:3000"])
    PVC[/"PVC beanie-data<br/>RWX - bulk - 1Gi label"/] -->|/data| SRV
    RT["HTTPRoute beanie<br/>beanie.&lt;app_domain&gt;"] -->|backendRef| SVC
  end

  RT -.->|parentRef| GW["Gateway lab<br/>ns gateway - platform layer"]

  classDef ext fill:#eee,stroke:#999,stroke-dasharray:3 3;
  class GW ext;
```

Why it looks like this:

- **`bulk`:** `/data` holds only `beanie.db` (SQLite, WAL), and the app has no
  export, so the NAS snapshots are its only backup. The 1Gi is a label.
- **One replica, `Recreate`:** SQLite on NFS holds only with one pod on one
  node over NFSv4.1.
- **No `command`:** the image starts `server.js`, which exempts only
  `POST /api/coffee` without an `Origin` from the CSRF check.
- **Probes hit `/healthz`.** `ORIGIN` is the only env.

Restore and updates: [Beanie](../../docs/src/workloads/beanie.md).
