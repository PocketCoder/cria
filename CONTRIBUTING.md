# Contributing

## Report a bug or suggest something

[Open an issue](https://github.com/PocketCoder/cria/issues/new/choose). For a bug, include your Cria version, your iOS or
macOS version, and your Vikunja version. Remove server addresses, tokens, and private tasks from screenshots and logs.

## Change the code

1. For anything bigger than a small fix, open an issue first so we can agree on it.
2. Branch off `dev`, not `main`: `feature/<name>` or `fix/<name>`.
3. Make the change. [`AGENTS.md`](AGENTS.md) has the conventions and the traps to avoid, for people as well as AI tools.
4. Run the checks, which need a Mac with Xcode, XcodeGen, and SwiftLint:

   ```sh
   (cd ios-native/CriaKit && swift test)
   (cd ios-native && swiftlint lint --strict)
   ```

   Turn on the pre-push hook, which runs the checks for what you changed:

   ```sh
   git config core.hooksPath .githooks
   ```

5. Open a draft pull request into `dev`, and mark it ready once it has been tested and reviewed. CI skips drafts. Start its title with `feat:`, `fix:`, or `docs:`, which sorts it in the release notes.

Building the apps is covered in the [README](README.md#building).

AI-assisted changes are fine. Read and test what you send.

## Licence

Cria is [AGPL-3.0-or-later](LICENSE), and contributions are accepted under the same licence.
