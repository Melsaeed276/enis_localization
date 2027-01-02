# Contract: Dictionary Generator CLI (Typed `dictionary.dart`)

This contract documents the inputs/outputs and the key precedence rule that must not regress.

## Inputs
The generator (`bin/generate_dictionary.dart`, invoked via `anas_localization:localization_gen` / `anas update --gen`) uses:

1. `SUPPORTED_LOCALES` (optional)
   - Comma-separated list of locale codes (example: `en,tr,ar`)
   - Overrides auto-discovery from configured lang directories.

2. `APP_LANG_DIR` (optional)
   - Path to a directory containing the app's `<locale>.json` files.
   - If unset or blank, the generator uses default candidate directories.

3. `OUTPUT_DART` (optional)
   - File path to write `dictionary.dart` to (primarily used by tests).

## Output
Writes a Dart source file containing:
- `class Dictionary` that extends the runtime base dictionary
- Typed accessors whose names are derived from translation key paths
- Getter/method semantics for parameterized templates, plurals, and (optionally) module surfaces

## Precedence rule (critical for this feature)
The app's own locale files are the only translation input.

- From the package root, the generator reads `example/assets/lang/<locale>.json`.
- From an app, it reads the app's `assets/lang/<locale>.json`, then `example/assets/lang/<locale>.json` (first match wins).
- The package's bundled `assets/lang/` files hold the catalog UI's strings and must never be read. Merging them put those strings in every app's `Dictionary` and failed any app using a language the package does not bundle.

## Determinism & Validation
- Same set of input JSON files -> same generated `dictionary.dart`
- Missing or unreadable locale files must fail with a non-zero exit code.
- Keyset/placeholder consistency across languages must be validated (generator already performs this check).

