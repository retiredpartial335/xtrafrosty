# AGENTS.md

Purpose: project commands, layout, and repository-specific contributor rules.

## Commands

```sh
flutter pub get
flutter run --dart-define-from-file=.env
flutter analyze
flutter test
flutter test test/path/to/file.dart
dart run build_runner build
```

`.env` is gitignored. Never put secrets, OAuth tokens, cookies, or credentials
in tracked files, logs, screenshots, or fixtures. Build-time injection does
not make a distributed secret confidential. `build_runner` runs after MobX or
`@JsonSerializable` changes; do not pass `--delete-conflicting-outputs`.

## Layout and conventions

- `lib/apis/`: API clients extend `BaseApiClient`.
- `lib/models/`: data models; commit generated `.g.dart` files, never edit them.
- `lib/screens/{feature}/`: feature screens and co-located stores.
- `lib/stores/`: global stores only; see `lib/stores/global_assets_store.dart`.
- `test/`: mirrors `lib/`; shared fixtures live in `test/fixtures/`.
- Keep stores feature-local; `lib/screens/settings/stores/auth_store.dart` is
  the MobX reference. Extract state/actions when that keeps widgets rendering.
- Changed logic ships with tests. Use `http_mock_adapter` (`DioAdapter`) with
  full URLs for HTTP tests; otherwise use `mocktail`.

## Constraints

- Flutter is pinned in `pubspec.yaml` under `environment.flutter`; CI reads it
  with `flutter-version-file`. Change that field only.
- Keep `flutter_secure_storage` v9, `package_info_plus` v9,
  `device_info_plus` v12, and the Git-pinned forks in `pubspec.yaml`.
- Keep `android.builtInKotlin=false` and `android.newDsl=false` in
  `android/gradle.properties`.
- Preserve the custom delegates in `ios/Runner/AppDelegate.swift` and
  `android/app/src/main/kotlin/.../MainActivity.kt`.
- Preserve the `ALLOW_DEBUG_SIGNED_RELEASE` branch in
  `android/app/build.gradle.kts`.
- Keep Helix `Bearer` tokens separate from Twitch web GQL cookies; playback
  uses the cookie, not the Helix token.
- `syncedChatDelay` is runtime-only; do not persist it.
- Keep `main.dart` secure-storage `deleteAll()`: it handles storage surviving
  uninstall on Android and iOS.

## Before finishing

Run `flutter analyze` and `flutter test` after code changes. If either fails
or cannot run, report the gap and reason; do not claim full verification.
Pure documentation changes do not require Flutter validation.

## Releases

Follow [`docs/release.md`](docs/release.md). Keep about three consecutive
versions in `assets/release-notes.md`, dropping only from the oldest end.
