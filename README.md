# Evens

An animated bill splitter built in Flutter. Throw each dish at whoever ate it, and the app works out who owes what, to the last cent.

<p>
  <img src="docs/throw.gif" width="24%" alt="Throwing each dish at whoever ate it">
  <img src="docs/receipt.png" width="24%" alt="The receipt: every dish and its price">
  <img src="docs/tip.png" width="24%" alt="The tip: slide until the coin smiles">
  <img src="docs/settle.png" width="24%" alt="Settling up: tear off who has paid">
</p>

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.32 or newer.

```bash
flutter pub get
flutter run
```

No receipt at hand? On the second step, tap **Try a sample bill**.

Only one package is used: `shared_preferences`, to save on the phone. Every animation is plain Flutter.

## How it works

1. **Slice the coin.** The logo wakes up, and your friends pop out of it.
2. **Who's eating?** Tap a face to wake it. Hold one to change or remove it.
3. **What's on the bill?** Add dishes. The picture picks itself from the name.
4. **Who had what?** Throw a dish at a face. Drop it on Everyone to share it. Tap a dish to choose just some people. Tap a face to take the last dish back.
5. **How was it?** Slide the tip until the coin smiles.
6. **Tear off who's paid.** When the last slip is gone, you're all even.

## Make it yours

| To change | Open |
|---|---|
| Colours and text styles | `lib/core/theme.dart` |
| Speed and feel of the animations | `M` in `lib/core/motion.dart` |
| Currency | `currency` in `lib/core/money.dart` |
| The first friends and the sample bill | `lib/core/store.dart` |
| Which words get which picture | `_guesses` in `lib/features/bill/sheets.dart` |
| Faces and hair | `lib/core/face.dart` |
| Logo | `lib/core/coin.dart` |
| App name | `ios/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml` |
| App id | Replace `com.example.evens` |

## Before you publish an app with it

- **It doesn't move money.** Marking someone as paid is a note to yourself.
- **Data stays on one phone.** To sync it, replace `load` and `_save` in `lib/core/store.dart`.
- **Android release builds use the debug key.** Set up [your own signing](https://docs.flutter.dev/deployment/android#sign-the-app).

## What's inside

| Folder | What it does |
|---|---|
| `lib/core/` | Theme, money, saved data, motion, faces, the coin |
| `lib/features/welcome.dart` | The coin you slice |
| `lib/features/home.dart` | What you're owed, and every bill |
| `lib/features/bill/` | The four steps. `flow.dart` runs them, `pile.dart` is the physics. |
| `lib/features/settle/` | The slips you tear off |
| `test/` | Run with `flutter test` |

It follows the phone's Reduce Motion and text size settings. Every throw can also be done with taps.

## If something goes wrong

- **Running on a real iPhone asks for a team:** open `ios/Runner.xcworkspace` in Xcode, choose Runner, then Signing & Capabilities, and pick your team.
- **"Resource fork, Finder information" on a Mac:** iCloud tags files on the Desktop and in Documents. Move the project to another folder, such as `~/dev`.

## Licence

Free to use in your own personal and commercial apps. Please don't resell or republish the kit itself. See [LICENSE](LICENSE).

The fonts, Syne and Inter, have their own licence, the SIL Open Font License. It is in `fonts/`.
