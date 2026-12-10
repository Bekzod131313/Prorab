# Forced and Soft App Updates

Required in every ZafiyTech project. The template already ships it; keep it working and never remove it.

## 1. Database

Migration `supabase/migrations/20261106120200_app_versions.sql`.

Table `public.app_versions`, one row per platform:

| Column | Meaning |
| :--- | :--- |
| `platform text PRIMARY KEY CHECK (platform IN ('ios','android'))` | Platform |
| `latest_version text` | Newest version in the store, e.g. `1.2.0` |
| `min_version text` | Lowest version allowed to run (default `0.0.0`) |
| `store_url text` | App Store / Play Store link |
| `updated_at timestamptz DEFAULT now()` | Last change |

- RLS on. One SELECT policy for `anon, authenticated` `USING (true)`, because the check runs before login.
- No client write policy. Rows change only at release time (section 4).

Usage tracking (same migration): `profiles.app_version`, `profiles.app_platform`, `profiles.last_opened_at`, and the `SECURITY DEFINER` RPC `report_app_usage(p_version, p_platform)` that updates only the caller's own profile. Executable by `authenticated` only.

## 2. Logic: `AppUpdateService`

`lib/base/services/app_update_service.dart`, registered in `lib/di_container.dart`.

- Installed version = `PackageInfo.fromPlatform().version` (the `1.2.0` part of `1.2.0+N` in `pubspec.yaml`).
- Fetch the row for the current platform.
- `installed < min_version` → **REQUIRED** (force update).
- `installed < latest_version` → **OPTIONAL** (soft update).
- Versions are compared number by number (`1.0.10` is newer than `1.0.9`) by `AppUpdateService.compareVersions`.
- **Never compare build numbers.** App Store restarts them for every new version: after `1.0.0 (11)` the next release can be `1.0.1 (3)`. A build-only check thinks 3 < 11 and never updates anyone.
- Otherwise, no row, any error, web, or Supabase not configured → **NONE**. Never lock users out because the check failed (offline, server down).
- `openStore(url)` opens `store_url` with `url_launcher`, `LaunchMode.externalApplication`.
- `reportUsage()` calls `report_app_usage` for a signed-in user; failures are ignored.

## 3. UI: `AppUpdateGate`

`lib/base/widgets/app_update_gate.dart`, wrapping the router output in `lib/my_app.dart`:

```dart
MaterialApp.router(builder: (context, child) => AppUpdateGate(child: child!))
```

- Checks on start and on every `AppLifecycleState.resumed` (`WidgetsBindingObserver`), so coming back from the store after updating lets the user in.
- **REQUIRED:** the whole app is replaced by a full-screen page: app logo, "Update required" title, one-line message, "Version X", one "Update" button. No close, no back (`PopScope(canPop: false)`), no way around it.
- **OPTIONAL:** the app stays usable with a small floating banner above the bottom nav: logo, "New version available · X", "Update" text button, close (X). Closing hides it for that version in this session; it shows again on the next launch or for a newer version.
- Strings in the ARB files (uz/ru/en): `updateRequiredTitle`, `updateRequiredMessage`, `updateVersion(version)`, `updateAvailable`, `updateAction`. Colors, text styles and sizes from the project design system.

## 4. Release procedure

1. Every release that users must get raises the version: `version: 1.2.0+N` → `1.2.1+M` in `pubspec.yaml`. The build number `+N` only has to be new for the store; it plays no part in updates.
2. Wait until the new version is **live** in the store (downloadable, not just submitted).
3. The developer tells AI: "1.2.1 is live on Android (or iOS). Soft update." or "... Force update."
4. AI writes the SQL for that platform's row and the developer runs it in the **Production** Supabase SQL Editor:
   - **Soft update:** `latest_version = '1.2.1'`, `min_version` unchanged.
   - **Force update:** also `min_version = '1.2.1'`.

   ```sql
   INSERT INTO public.app_versions (platform, latest_version, min_version, store_url)
   VALUES ('android', '1.2.1', '1.2.1', 'https://play.google.com/store/apps/details?id=<package>')
   ON CONFLICT (platform) DO UPDATE SET
     latest_version = EXCLUDED.latest_version,
     min_version    = EXCLUDED.min_version,   -- soft update: keep the current value instead
     store_url      = EXCLUDED.store_url,
     updated_at     = now();
   ```
5. AI reads the row back through the read-only Production MCP to confirm.

Rules:
- **Never raise `min_version` before that version is downloadable**, or users are stuck on a screen whose button leads nowhere.
- Each platform has its own row, because iOS and Android builds go live at different times. Update only the platform that just went live.
- Before dropping a column or table the old app still uses, force-update everyone past that version first.
- A fix that must reach everyone needs a new version number; a new build of the same version is never offered as an update.
