# homelab-apps

What runs on the cluster, reconciled by Flux. The layer below
[platform](https://github.com/Sojamann/homelab) which installs Flux and
then stops.

## Layout

```
clusters/lab/              the entrypoint -- FluxInstance.spec.sync.path points here
infrastructure/controllers shared services -- operators and charts the apps depend on
infrastructure/configs     CRs naming kinds the controllers install -- rules, scrapes, dashboards
apps/                      a Flux Kustomization per app, plus its directory
```

diagram:
```mermaid
graph TD
  ROOT["homelab-apps<br/>clusters/lab<br/>(created by the FluxInstance)"]

  ROOT -->|applies| INFRA["infrastructure<br/>./infrastructure/controllers<br/>prune - wait"]
  ROOT -->|applies| CFG["infrastructure-configs<br/>./infrastructure/configs<br/>prune - wait"]
  ROOT -->|applies| APPS["apps<br/>./apps<br/>prune - wait"]

  CFG -.->|dependsOn| INFRA
  APPS -.->|dependsOn| CFG

  APPS -->|applies| DH["dhs<br/>./apps/dhs<br/>prune - wait"]
  APPS -->|applies| EX["excalidash<br/>./apps/excalidash<br/>prune - wait"]
  APPS -->|applies| FJ["forgejo<br/>./apps/forgejo<br/>prune - wait"]
  APPS -->|applies| GL["glance<br/>./apps/glance<br/>prune - wait"]
  APPS -->|applies| HL["household-ledger<br/>./apps/household-ledger<br/>prune - wait"]
  APPS -->|applies| IM["immich<br/>./apps/immich<br/>prune - wait"]
  APPS -->|applies| KB["kassenbuch<br/>./apps/kassenbuch<br/>prune - wait"]
  APPS -->|applies| ML["mealie<br/>./apps/mealie<br/>prune - wait"]
  APPS -->|applies| MM["memos<br/>./apps/memos<br/>prune - wait"]
  APPS -->|applies| NC["nextcloud<br/>./apps/nextcloud<br/>prune - wait"]
  APPS -->|applies| ST["supplement-tracker<br/>./apps/supplement-tracker<br/>prune - wait"]
  APPS -->|applies| VW["vaultwarden<br/>./apps/vaultwarden<br/>prune - wait"]
```
> every Kustomization substitutes from the `cluster-vars` Secret (domains, tailnet suffix, Telegram chat id), written by the platform layer

## Infrastructure
Shared services the apps depend on being installed, operators and the like.
Two Kustomizations, because a CR cannot be applied in the same pass as the
chart that defines its kind:

- `infrastructure` -> `controllers/`: the charts. Nothing here may name a CRD
  another chart in this tier installs. The name predates the split and must
  not change -- renaming prunes the CNPG release, its CRDs, and every database.
- `infrastructure-configs` -> `configs/`: CRs no app owns (scrape targets
  outside the cluster, rules, dashboards, the apps-tier network baseline). A CR an app owns belongs beside that
  app instead -- unless the app is itself in `controllers/`.

| Name                  | Description       | Namespace        | Docs                         |
|-----------------------|-------------------|------------------|------------------------------|
| cloudnative-pg        | postgres operator | `cnpg-system`    | [topic](../docs/src/platform/cloudnative-pg.md) |
| pocket-id             | OIDC provider     | `pocket-id`      | [link](./docs/pocket-id.md)  |
| tailscale             | tailnet egress    | `tailscale`      | [link](./docs/tailscale.md)  |
| victoria-metrics      | metrics + grafana | `monitoring`     | [link](./docs/monitoring.md) |
| zot                   | OCI registry      | `zot`            | [link](./docs/zot.md)        |

Versions live in the manifests only (`repository.yaml` / `release.yaml` /
`server.yaml` per directory), so a Renovate bump cannot leave a stale copy.

Grafana is served at `grafana.<app_domain>`; VMUI, VictoriaLogs and
Alertmanager at `metrics.`, `logs.` and `alertmanager.<app_domain>`, the registry at `registry.<app_domain>`, Pocket
ID at `login.<app_domain>`.

## Updates
Renovate (`renovate.json`) bumps chart versions and public images; merging is
deploying. Policy: [Maintenance](../docs/src/maintenance.md#renovate).

## Apps
Every app is its own Flux `Kustomization`, so it reconciles separately, and
lives in its own namespace together with its secrets and storage.

| Name               | Description                    | Domain                      | Docs                                 |
|--------------------|--------------------------------|-----------------------------|--------------------------------------|
| dhs                | Db dump + scrape of the DHS box, over the tailnet | --                 | [link](./docs/dhs.md)                |
| excalidash         | Whiteboards (Excalidraw)       | `draw.<app_domain>`         | [link](./docs/excalidash.md)         |
| forgejo            | Issues, projects, GitHub mirrors | `git.<app_domain>`        | [link](./docs/forgejo.md)            |
| glance             | Lab start page, release feed   | `dash.<app_domain>`         | [link](./docs/glance.md)             |
| household-ledger   | Household expenses and balances | `ledger.<app_domain>`      | [link](./docs/household-ledger.md)   |
| immich             | Photos: phone backup, faces, search | `photos.<app_domain>`  | [link](./docs/immich.md)             |
| kassenbuch         | Kassenbuch of the Verein       | `kassenbuch.<app_domain>`   | [link](./docs/kassenbuch.md)         |
| mealie             | Recipes, meal plan, shopping list | `recipes.<app_domain>` | [link](./docs/mealie.md)             |
| memos              | Notes, on trial                | `notes.<app_domain>`        | [link](./docs/memos.md)              |
| nextcloud          | Files: web UI, share links, sync | `files.<app_domain>`      | [link](./docs/nextcloud.md)          |
| supplement-tracker | Household supplement tracker   | `supplements.<app_domain>`  | [link](./docs/supplement-tracker.md) |
| vaultwarden        | Household password manager     | `passwords.<app_domain>`    | [link](./docs/vaultwarden.md)        |

App pages: [Workloads](../docs/src/workloads/index.md).

- **`enableServiceLinks: false`, always.** The kubelet injects a Docker-link
  variable per Service in the namespace -- `{SERVICE_NAME}_PORT=tcp://ip:port`
  and friends. Which might lead to unwanted configurations.
