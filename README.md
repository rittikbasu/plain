<img src="Artwork/Preview.png" width="100" alt="Plain app icon">

# Plain

I checked which apps could control my entire Mac and found one I kept around for a single keyboard shortcut.

I didn’t want to trust a third-party app with that much access just to paste some text. So I did the reasonable thing and had my agent build me a whole Mac app for one keyboard shortcut.

**⌥V** pastes plain text. If you copy a link, Plain also strips common tracking parameters. **⌘V** works as usual.

For example, `https://youtu.be/abc?si=tracking&t=42` becomes `https://youtu.be/abc?t=42`. You keep the timestamp.

Plain only cleans standalone web links. It leaves common signed, login and payment links alone, and can unwrap a Google redirect with one explicit HTTPS destination. It never follows a link. If you need the exact URL, use **⌘V**.

## Privacy

Plain runs locally. It doesn’t watch the clipboard in the background, keep a history, or make network requests.

It uses the destination app’s paste command when it can. Sometimes it temporarily puts clean text on the clipboard. Plain restores the original shortly after the first read, or after two seconds if nothing reads it. A clipboard manager can trigger that first read too. During that brief window, ⌘V can paste the clean version.

If you copy something new, Plain leaves it alone. If restoration fails twice, Plain keeps the original in memory and offers to retry.

## Build it

You’ll need Xcode with the macOS 27.3 SDK or newer. Plain runs on macOS 14 and up.

```sh
git clone https://github.com/rittikbasu/plain.git
cd plain
./build.sh
open .build
```

Move **Plain.app** to Applications and open it. The build uses your local Apple Development identity if available. Use `SIGN_IDENTITY=- ./build.sh` for ad hoc signing.

## First paste

Plain needs permission to paste into other apps. On macOS 27.3 or later, press **⌥V** and choose which apps to allow. You can also grant access to all apps, but that gives Plain the same broad control that got me looking into this in the first place.

If the prompt doesn’t appear, add Plain in **System Settings → Privacy & Security → System & App Protection Override**. On older versions, use **Accessibility**.

Click the loop in the menu bar to turn off link cleanup, launch at login, or hide the icon. To bring it back, open Plain again from Spotlight.

Run `./test.sh` for the local tests or `./test.sh --integration` to also test pasting into a separate AppKit process. The integration test needs Accessibility permission for the test runner.
