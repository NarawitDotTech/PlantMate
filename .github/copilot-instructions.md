# Project Guidelines

## Code Style
- Use Flutter and Dart conventions with null safety enabled.
- Keep feature UI under `lib/features/<feature>/presentation/`.
- Use Riverpod providers for shared app services and state wiring.
- Keep route paths centralized in `lib/core/router.dart` and navigate with `go_router` (`context.go` or `context.push`).

## Architecture
- App entry is `lib/main.dart` with app-level configuration in `lib/core/`.
- Navigation is defined in `lib/core/router.dart` with a `ShellRoute` for bottom-tab pages.
- Shared shell UI and tab switching logic lives in `lib/presentation/main_scaffold.dart`.
- Feature modules include `auth`, `garden`, `plant_identification`, `chatbot`, and `iot_dashboard` under `lib/features/`.

## Build and Test
- Install dependencies: `flutter pub get`
- Run app: `flutter run`
- Static analysis: `flutter analyze`
- Run tests: `flutter test`

## Conventions
- When a value is used in a route path segment (for example plant names), always URL-encode it with `Uri.encodeComponent(...)` before navigation.
- For dynamic route params, define paths in `go_router` as `/path/:param` and read with `state.pathParameters`.
- Keep backend setup details in docs and link to them instead of duplicating.

## Documentation
- Supabase setup and SQL policies: `supabase_setup_instructions.md`
- General project overview: `README.md`
