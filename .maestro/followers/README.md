# Followers flows (not CI)

Cover `feat-followers`: private profile, follow request (`/solicitudes`), suggested users, followed-users list in Buscar.
Run from repo root, e.g.:

    maestro test -e TEST_EMAIL=... -e TEST_PASSWORD=... -e TEST_NAME="Test User" \
      -e ADMIN_EMAIL=... -e ADMIN_PASSWORD=... -e ADMIN_FIRST_NAME=Admin \
      .maestro/followers/01-private-profile-follow-request.yaml

- `01` needs two accounts and the 4 `20261107*` migrations on the target Supabase. It restores state (A public, B not following).
- `02` depends on live suggestions and persists the dismissal.
- Shared steps live in `.maestro/subflows/` (`login-as`, `logout`, `open-user-profile`).
- Validated on an emulator on 2026-11-11 (3/3); not re-run on `fix-UI/UX`. Watch the "Siguiendo" label: it is now the profile button, the profile counter and a Feed scope pill.
- `02` works because "Sugeridos para ti" renders above the Feed tabs (default tab Social); the `when:` only guards missing live data.
