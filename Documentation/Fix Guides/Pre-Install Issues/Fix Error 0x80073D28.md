# WSABuilds &nbsp; &nbsp; <img src="https://img.shields.io/github/downloads/MustardChef/WSABuilds/total?label=Total%20Downloads&style=for-the-badge"/> &nbsp; 

---
## Issue: <br /> Error 0x80073D28 (or 0x80073CFB) when installing WSA on a standard (non-admin) user account
### Preface:
##### This issue happens when the PC has a separate administrator account and WSA is installed for a standard user account (reported in [issue #827](https://github.com/MustardChef/WSABuilds/issues/827)). There are two causes:

##### **1. 0x80073D28 "administrator privileges are required to install packaged service":** WSA contains a Windows service (``WsaService``). Windows only lets this service be registered by a user whose *own* account is an administrator. When a standard user runs ``Run.bat`` and enters the admin account's password in the UAC prompt, the installer runs **as the admin account**, not as the standard user, so WSA can never be registered for the standard user this way.

##### **2. 0x80073CFB "another user has already installed an unpackaged version":** ``Run.bat`` registers WSA straight from the extracted folder (Developer Mode registration). That kind of registration can only belong to **one user account at a time**, so if WSA is already registered on another account, it cannot be registered again on a second one.

---
## Solution

##### The workaround is to make the standard user an administrator for a few minutes, install WSA *from that user's own account*, then make the account standard again. WSA keeps working afterwards.

<br />

**1. Sign in to the administrator account, open PowerShell (as Admin) and remove WSA from every account:**

```powershell
Get-AppxPackage -AllUsers -Name "MicrosoftCorporationII.WindowsSubsystemForAndroid" | Remove-AppxPackage -AllUsers
```

<br />

**2. Still on the administrator account, temporarily add the standard user to the Administrators group (replace ``DailyUser`` with the standard account's name):**

```powershell
Add-LocalGroupMember -Group Administrators -Member DailyUser
```

<br />

**3. Sign out, then sign in to the standard user account (the group change only applies after signing in again)**

<br />

**4. Make sure the extracted WSA folder is somewhere this account can read, such as ``C:\WSA`` (not inside the admin account's user folder)**

<br />

**5. Run ``Run.bat`` and click Yes on the UAC prompt. It now runs as this account, so WSA is registered for this account**

<br />

**6. Sign out, sign in to the administrator account, and make the account standard again:**

```powershell
Remove-LocalGroupMember -Group Administrators -Member DailyUser
```

<br />

**7. Sign in to the standard account again and open WSA**

<br />

##### Notes:
- Only one account on the PC can have WSA at a time. To move it to another account, repeat from step 1.
- Updating WSA re-registers it, so updates need steps 2 to 7 again.

> [!WARNING]
> This workaround follows from how Windows handles packaged services and UAC, but it has not yet been confirmed on a two-account PC. If it does or does not work for you, please comment on [issue #827](https://github.com/MustardChef/WSABuilds/issues/827).

<br />

---

## Have futher question or need help?

#### Join the Discord if you have any other questions or need help!

[<img src="https://invidget.switchblade.xyz/2thee7zzHZ" style="width: 400px;"/>](https://discord.gg/2thee7zzHZ)
