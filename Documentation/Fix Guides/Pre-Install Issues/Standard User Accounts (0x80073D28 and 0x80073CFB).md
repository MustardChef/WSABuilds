# Installing WSABuilds on a standard (non-admin) user account

Related upstream report: MustardChef/WSABuilds#827.

## Why it fails

WSABuilds is installed with `Add-AppxPackage -Register .\AppxManifest.xml`.
That is a *developer-mode, per-user registration of loose files*, and it has
two hard limits:

1. **The package contains a packaged Windows service** (`WsaService`,
   `desktop6:Service ... StartAccount="localSystem"`). Windows only lets a
   per-user registration create that service when the *registering user's
   own token* is an administrator.
   - A standard user registering it gets **0x80073D28**
     (`ERROR_PACKAGED_SERVICE_REQUIRES_ADMIN_PRIVILEGES`).
   - "Run as administrator" from a standard account does not help: UAC asks
     for the *admin account's* credentials, so the elevated PowerShell runs
     **as the admin account**, and anything it registers belongs to the admin,
     not to the standard user.
2. **A loose-file registration can belong to only one user at a time.** If any
   other account already has it registered, the next user gets
   **0x80073CFB** ("another user has already installed an unpackaged version").

The official WSA avoided both because the Microsoft Store installed a signed
package system-wide. WSABuilds packages are modified, so Microsoft's signature
no longer applies and the loose-file route is the only one that works out of
the box.

## Workaround: register it as the standard user while that user is briefly an admin

This makes the standard account the one (and only) owner of the registration.
Afterwards the account goes back to standard and WSA keeps working, because the
service was created during registration and is started by the app itself.

1. **On the admin account**, remove WSA from every account and clean up:

   ```powershell
   Get-AppxPackage -AllUsers -Name MicrosoftCorporationII.WindowsSubsystemForAndroid | Remove-AppxPackage -AllUsers
   ```

2. **On the admin account**, temporarily add the standard user to Administrators
   (replace `DailyUser`):

   ```powershell
   Add-LocalGroupMember -Group Administrators -Member DailyUser
   ```

3. **Sign out of the standard account completely and sign back in** (group
   changes only apply to a new sign-in).
4. **On the standard account**, run `Run.bat` from the WSA folder and accept the
   UAC prompt. It now elevates as *this* user.
5. Check it worked, still on the standard account:

   ```powershell
   Get-AppxPackage MicrosoftCorporationII.WindowsSubsystemForAndroid
   ```

6. **On the admin account**, make the user standard again, then have them sign
   out and back in:

   ```powershell
   Remove-LocalGroupMember -Group Administrators -Member DailyUser
   ```

Notes:

- Keep the WSA folder somewhere the standard user can read, such as
  `C:\WSA`, not inside the admin's profile.
- Updating WSA later needs the same steps (2 to 6), because updating
  re-registers the package.
- Only one account on the PC can have WSA at a time (limit 2 above). To move it
  to another account, unregister it first with step 1.

## Status

The cause is confirmed from Windows' error codes and how UAC elevation works.
The workaround follows from that but has **not yet been tested on a
two-account machine**. Please report back in the fork's issues if it does or
does not work for you.

A true all-users install (signed MSIX + `Add-AppxProvisionedPackage`) would
remove both limits, but needs the package re-signed with a local certificate
and the two `.sccd` custom-capability files rewritten for that certificate.
That is not implemented yet.
