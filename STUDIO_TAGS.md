# STUDIO COLLECTIONSERVICE TAGS & ATTRIBUTES CONTRACT

Synced with `src/shared/Contracts.luau` (Single Source of Truth validated by `harness/gate.py`).

## CollectionService Tags (`Contracts.Tags`)
`Contracts.Tags` is currently empty (`Tags = {}`). Register any new world, interactable, or hazard `CollectionService` tags in `src/shared/Contracts.luau` and document their attached instance type and required attributes here before referencing them in server or client scripts.

| Tag Name (`Contracts.Tags.*`) | Attached To | Required Attributes | Purpose |
| :--- | :--- | :--- | :--- |
| *(none registered yet)* | — | — | Add open-world tags in `Contracts.luau` as needed |

## Remotes (`ReplicatedStorage/Remotes`)
Registered in `src/shared/Contracts.luau` (`Contracts.Remotes`) and auto-created at runtime by `src/server/Boot.server.luau`.

| Remote Name (`Contracts.Remotes.*`) | Direction | Purpose |
| :--- | :--- | :--- |
| `SetStanceState` | Client -> Server | Requests `"Stand" \| "Crouch" \| "Crawl"` stance updates |
| `SetSprintState` | Client -> Server | Requests sprint state updates and updates server speed/noise limits |
| `SetSlowWalkState` | Client -> Server | Requests slow-walk state updates and updates server speed/noise limits |
| `UpdateHeadLook` | Client -> Server | Replicates clamped R6 head-look pitch/yaw angles across clients |
