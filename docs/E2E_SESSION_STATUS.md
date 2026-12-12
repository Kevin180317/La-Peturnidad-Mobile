# E2E Work — Session Status

> Handoff file for resuming the Maestro E2E work. Update **Last update** and **Next steps** at the end of each session.
> Detailed results and coverage live in [`E2E_TEST_RESULTS.md`](E2E_TEST_RESULTS.md).

## Last update — 2026-11-28 (branch `fix-UI/UX`)

- 10 CI flows in `.maestro/flows/` (01–05 auth/session, 06 register validation, 07 register-extended exit, 08 pet form whitespace, 09 feed scope, 10 new chat sheet). **10/10 passed** on a local emulator (Pixel_8, API 37) with a release APK rebuilt that day from this branch. Commit `0a18cfe`.
- Followers flows (`.maestro/followers/`) and screenshot flows were **not** re-run on this branch.
- `04-pet-views.yaml` (screenshots) lost its manual `scroll` after "Editar" (the form now auto-scrolls); not re-run.
- Local setup used on this machine: Node 20.10 only, so the build ran Gradle with a `node` shim that execs `bun --bun`; JDK 17 at `~/tools/jdk-17.0.20+8`; AVD `Pixel_8`; Maestro 2.11.0.

## Known issues

- **Maestro driver flakiness:** back-to-back runs can hang with `DeviceServerDiedException ... DEADLINE_EXCEEDED` on the first `inputText`. Fix between runs: `adb shell am force-stop dev.mobile.maestro`, the same for `dev.mobile.maestro.test`, and `adb forward --remove-all`. Do not `pkill -f maestro.cli` from a shell whose own command line contains that string. Heavy CPU load (a Gradle build in parallel) also makes the driver time out at startup.
- Flow `10` asserts the city "Tijuana" on a row of the "Nuevo mensaje" sheet (test account follows the admin account); it breaks if that account's follows or city change.
- Credentials: `.maestro/.env` uses lowercase keys (`test_email`, ...) while flows read `TEST_EMAIL`/`TEST_PASSWORD`; pass them with `-e`. The passwords do not meet the current signup rules (no symbol): fine for login, would fail a signup/reset flow.

## Next steps (in order)

1. Re-run `.maestro/followers/` on this branch (needs 2 accounts) and the screenshot flows `04`, `05`, `06` (feed publish now switches to "Mías").
2. Dashboard flows still missing (see backlog in `E2E_TEST_RESULTS.md`): add/edit/delete pet, create/delete emergency alert, "Lo encontré", post/comment, groups, chat send.
3. Add `testID`s where label selectors are fragile (dashboard tab bar, `PetForm` save, "Siguiendo" button vs feed scope pill).
4. Extract a shared `login` subflow so 05 stops running all of 04.
5. Log the nightly CI result (`gh run list --workflow e2e.yml`) in `E2E_TEST_RESULTS.md`.

## Open decisions

- Second test account in CI for two-user flows (found pet, messaging, follows): create it, or seed data instead?
- Moderator account for `panel-moderacion`: in scope?
- Test-data cleanup: delete through the UI at the end of each flow, or a Supabase cleanup step.

## Quick reference

- Repo secrets used by `e2e.yml`: `EXPO_PUBLIC_SUPABASE_URL`, `EXPO_PUBLIC_SUPABASE_ANON_KEY`, `E2E_TEST_EMAIL`, `E2E_TEST_PASSWORD`. CI runs `.maestro/flows/` (the directory, not `config.yaml`)
- App id: `com.idarko.lapeturnidad`
- Profile bootstrap data: CP `22220` → colonia "Hacienda el Colorado"
- `testID`s used by flows: `login-submit` (`app/login.tsx`) and `confirm-modal-confirm` (`ConfirmModal`)
