# WSA Paste Fix (Ctrl+V for Android apps)

**Bug:** in some Android apps under WSA (Roblox and other games built on a
native engine, including script editors inside them), Ctrl+V does nothing.
Right-click > Paste works, because that goes through Android's own text menu,
but the app never handles Ctrl+V as a key combo.

**Fix:** a small background helper. When an Android window is in front and you
press Ctrl+V, it takes the Windows clipboard text and types it into the
focused Android field with `adb shell input text`. Everywhere else Ctrl+V
works as normal.

- Multi-line text is kept (each line break is sent as Enter).
- Tabs are pasted as 4 spaces so focus doesn't jump out of the field.
- `%s` is handled (Android's `input text` would otherwise turn it into a space).
- Only text is pasted. Emoji and other non-ASCII characters may be skipped,
  because `input text` can only type keyboard characters.
- Long text types at keyboard speed, so a big script takes a few seconds.

## Needs

- adb: `winget install Google.PlatformTools`
- WSA Settings > Advanced settings > **Developer mode** on, and this PC
  allowed on the "Allow USB debugging" popup.

## Install

```powershell
powershell -ExecutionPolicy Bypass -File ".\Install-PasteFix.ps1"
```

This starts it now and adds **WSA Paste Fix** to your Startup folder so it
runs at sign-in. No admin needed.

Remove it with:

```powershell
powershell -ExecutionPolicy Bypass -File ".\Install-PasteFix.ps1" -Uninstall
```

A log of pastes is kept at `%LOCALAPPDATA%\WsaPasteFix\paste.log`.

## Files

- `WsaPasteFix.cs`: the keyboard hook and paste logic (compiled at start, no build step)
- `WSA-PasteFix.ps1`: finds adb and starts the helper
- `Install-PasteFix.ps1`: start now + add or remove the startup entry
