# WSABuilds &nbsp; &nbsp; <img src="https://img.shields.io/github/downloads/MustardChef/WSABuilds/total?label=Total%20Downloads&style=for-the-badge"/> &nbsp; 
<br/>


## Issue: Ctrl+V Does Not Paste Into Some Android Apps

### Preface: 
##### Text copied on Windows can be pasted into an Android app with right-click > Paste, but pressing Ctrl+V does nothing. This happens in apps that draw their own UI with a game engine (for example Roblox, and script editors running inside it). The Windows clipboard does sync to Android correctly; these apps simply never handle Ctrl+V as a key combination.

> [!NOTE]
> Normal Android text boxes (browsers, notes apps, etc.) are not affected. If Ctrl+V does not work anywhere, see [Keyboard Is Not Working](https://github.com/MustardChef/WSABuilds/blob/master/Documentation/Fix%20Guides/Post-Install%20Issues/Keyboard%20Is%20Not%20Working.md) first.


## Solution:

#### Use WSAPasteFix, a small background script from [WSABuilds Utilities](https://github.com/MustardChef/WSABuilds/tree/master/WSABuilds%20Utilities/Paste%20Fix%20Script). When an Android window is in front and you press Ctrl+V, it types the Windows clipboard text into the focused Android text box. Ctrl+V in every other window works as normal.

<br />

#### 1. ***Install ADB by opening PowerShell and running:***

```powershell
winget install Google.PlatformTools
```

<br />

#### 2. ***Open WSA Settings, go to Advanced settings and enable Developer mode***

<br />

#### 3. ***Download the [Paste Fix Script](https://github.com/MustardChef/WSABuilds/tree/master/WSABuilds%20Utilities/Paste%20Fix%20Script) folder and keep it somewhere permanent (for example ``C:\WSA-Tools\Paste Fix Script``)***

<br />

#### 4. ***Open PowerShell in that folder and run:***

```powershell
powershell -ExecutionPolicy Bypass -File .\WSAPasteFix.ps1 -Install
```

##### This starts it now and adds it to your Startup folder so it runs every time you sign in. No administrator rights are needed.

<br />

#### 5. ***The first time you paste, WSA shows an "Allow USB debugging" popup. Tick "Always allow from this computer" and click Allow***

<br />

#### 6. ***Click into the Android text box and press Ctrl+V***

<br />

##### Notes:
- Line breaks are kept, so multi-line text such as scripts pastes correctly. Tabs are pasted as 4 spaces.
- Long text is typed out, so it can take a few seconds to appear.
- Only keyboard characters can be typed, so emoji and some non-English characters may be skipped.
- To remove it, run ``powershell -ExecutionPolicy Bypass -File .\WSAPasteFix.ps1 -Uninstall``
- A log is kept at ``%LOCALAPPDATA%\WSAPasteFix\paste.log`` if you need to report a problem.


<br />

---

## Have futher question or need help?

#### Join the Discord if you have any other questions or need help!

[<img src="https://invidget.switchblade.xyz/2thee7zzHZ" style="width: 400px;"/>](https://discord.gg/2thee7zzHZ)
