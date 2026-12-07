# PUSH.md — status & remaining steps

## Status (2026-12-07)

- ✅ All local work is DONE: full Theos project, git repo initialised on
  `main`, initial commit made, and tag `v0.1.0` created locally.
- ✅ **Repo created** 2026-12-07: https://github.com/alexanderclin/AppMuteFAB
  (public, empty at creation). All 14 files are on remote `main`
  (per-file connector pushes; the workflow file went in via the GitHub
  web UI because the GitHub App lacks the Workflows permission).
  The Build workflow publishes the v0.1.0 Release on a `main` push
  as well as on a `v*` tag push.
- **Build history:** Run #1 (51s) — setup/Theos/SDK passed, failed at
  `make package`: `FABController.m` used deprecated
  `UIApplication.keyWindow`, a hard error under the iOS 26 SDK.
  Fixed in c1d3586 (scene-based window lookup). The 51s run also
  proved the Nov 29 billing lock is gone. Run #2 — never executed:
  queued 15 min, cancelled by GitHub for macOS arm64 runner capacity
  ("job was not acquired by Runner"). This PUSH.md update push
  re-triggers the Build workflow on `main`.

## Remaining steps (in order)

0. **(User, if still locked)** Clear the GitHub billing lock at
   https://github.com/settings/billing — otherwise Actions won't start.
1. **Reconnect GitHub** for Muse (Connectors → GitHub), or push
   manually with any working git credentials:
   ```sh
   cd ~/workspace/AppMuteFAB
   git remote add origin https://github.com/alexanderclin/AppMuteFAB.git
   ```
2. **Create the repo** `alexanderclin/AppMuteFAB` on GitHub
   (public, no README/.gitignore — this repo already has both).
   If Muse's GitHub App will be used to push, also select this repo in
   the Muse GitHub App installation so it has access.
3. **Push main and the tag:**
   ```sh
   git push -u origin main
   git push origin v0.1.0
   ```
4. **Verify the Actions run**: repo → Actions → "Build" workflow.
   The `main` push should produce a green run with an `AppMuteFAB`
   artifact; the `v0.1.0` tag push triggers the release job.
   If it fails in ~1 second, that's the billing lock (step 0), not the
   workflow — the workflow itself mirrors the standard Theos setup.
5. **Verify the release**: repo → Releases → `v0.1.0` should have both
   assets attached:
   - `AppMuteFAB.dylib` ← the injectable dylib
   - the built `.deb` (e.g. `com.alexanderclin.appmutefab_0.1.0_iphoneos-arm64.deb`)
6. Delete this file (or update it to "released") once step 5 checks out.

## Local verification already done

See the commit message / chat report for the run: file structure,
plist parse, and Makefile variable checks passed. A real compile was
**not** run locally — this VM is Linux with no Theos, no clang, and no
iOS SDK. First true compile is the Actions run in step 4; treat any
build error there as the first compiler feedback, not a surprise.
