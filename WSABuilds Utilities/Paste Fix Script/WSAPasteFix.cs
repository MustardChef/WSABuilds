// WSAPasteFix
// Version: 0.0.1a
//
//
// This file is part of the WSABuilds project.
//
// WSAPasteFix is free software: you can redistribute it and/or modify
// it under the terms of the GNU Affero General Public License as
// published by the Free Software Foundation, either version 3 of the
// License, or (at your option) any later version.
//
// WSAPasteFix is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU Affero General Public License for more details.
//
// You should have received a copy of the GNU Affero General Public License
// along with WSAPasteFix.  If not, see <https://www.gnu.org/licenses/>.
//
// Copyright (C) 2026 NotMe2007
//
//
// How it works:
//   A low-level keyboard hook (WH_KEYBOARD_LL) watches for Ctrl+V. If the
//   window in front belongs to WsaClient.exe (every Android app window does),
//   the key press is swallowed and the clipboard text is typed into the
//   focused Android field with `adb shell input text`.
//
//   `input text` has two quirks this works around:
//     - it turns "%s" into a space, so "%s" is sent as "%" then "s";
//     - a newline can't be passed safely, so each line break is sent as
//       KEYCODE_ENTER (66).
//   Each line is pushed to the device as a file and read with $(cat ...) so
//   quotes, $ and backticks in the text are never interpreted by the shell.
//
// Compiled at runtime by WSAPasteFix.ps1 (Add-Type), no build step needed.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

public static class WSAPasteFix
{
    const int WH_KEYBOARD_LL = 13;
    const int WM_KEYDOWN = 0x0100;
    const int WM_SYSKEYDOWN = 0x0104;
    const int VK_V = 0x56;
    const int VK_CONTROL = 0x11;
    const int VK_MENU = 0x12;
    const int VK_SHIFT = 0x10;
    const int VK_LWIN = 0x5B;
    const int VK_RWIN = 0x5C;
    const string Remote = "/data/local/tmp/wsapaste";

    delegate IntPtr HookProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    struct KBDLLHOOKSTRUCT { public uint vkCode, scanCode, flags, time; public IntPtr dwExtraInfo; }

    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowsHookEx(int idHook, HookProc fn, IntPtr hMod, uint threadId);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vKey);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string name);

    static HookProc _proc = Callback;   // keep delegate alive
    static IntPtr _hook = IntPtr.Zero;
    static int _busy = 0;
    static string _adb;
    static string _device;
    static string _log;

    public static void Run(string adbPath, string device, string logPath)
    {
        _adb = adbPath; _device = device; _log = logPath;
        _hook = SetWindowsHookEx(WH_KEYBOARD_LL, _proc, GetModuleHandle(null), 0);
        if (_hook == IntPtr.Zero) throw new Exception("SetWindowsHookEx failed: " + Marshal.GetLastWin32Error());
        Log("started, adb=" + _adb);
        Application.Run();
        UnhookWindowsHookEx(_hook);
    }

    static bool Down(int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; }

    static bool AndroidWindowInFront()
    {
        uint pid;
        GetWindowThreadProcessId(GetForegroundWindow(), out pid);
        if (pid == 0) return false;
        try { return Process.GetProcessById((int)pid).ProcessName.Equals("WsaClient", StringComparison.OrdinalIgnoreCase); }
        catch { return false; }
    }

    static IntPtr Callback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0 && (wParam == (IntPtr)WM_KEYDOWN || wParam == (IntPtr)WM_SYSKEYDOWN))
        {
            var k = (KBDLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(KBDLLHOOKSTRUCT));
            if (k.vkCode == VK_V && Down(VK_CONTROL) && !Down(VK_MENU) && !Down(VK_SHIFT)
                && !Down(VK_LWIN) && !Down(VK_RWIN) && AndroidWindowInFront())
            {
                string text = null;
                try { if (Clipboard.ContainsText()) text = Clipboard.GetText(); } catch { }
                if (!string.IsNullOrEmpty(text))
                {
                    if (Interlocked.CompareExchange(ref _busy, 1, 0) == 0)
                    {
                        string t = text;
                        ThreadPool.QueueUserWorkItem(delegate { try { Paste(t); } catch (Exception e) { Log("error: " + e.Message); } finally { _busy = 0; } });
                    }
                    return (IntPtr)1; // swallow the V so the app doesn't also get it
                }
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    // `input text` turns "%s" into a space and can't take a newline from a
    // shell argument safely, so split the text and send those pieces apart.
    static void Paste(string text)
    {
        // Tab would move focus out of the field, so paste it as 4 spaces.
        text = text.Replace("\r\n", "\n").Replace("\r", "\n").Replace("\t", "    ");
        string dir = Path.Combine(Path.GetTempPath(), "wsapaste");
        if (Directory.Exists(dir)) Directory.Delete(dir, true);
        Directory.CreateDirectory(dir);

        var sh = new StringBuilder();
        var utf8 = new UTF8Encoding(false);
        int n = 0;
        string[] parts = text.Split(new[] { "%s" }, StringSplitOptions.None);
        for (int p = 0; p < parts.Length; p++)
        {
            if (p > 0) { sh.Append("input text '%'\ninput text 's'\n"); }
            string[] lines = parts[p].Split('\n');
            for (int l = 0; l < lines.Length; l++)
            {
                if (l > 0) sh.Append("input keyevent 66\n");
                if (lines[l].Length == 0) continue;
                string name = "s" + (n++) + ".txt";
                File.WriteAllText(Path.Combine(dir, name), lines[l], utf8);
                sh.Append("input text \"$(cat " + Remote + "/" + name + ")\"\n");
            }
        }
        sh.Append("rm -rf " + Remote + "\n");
        File.WriteAllText(Path.Combine(dir, "run.sh"), sh.ToString(), utf8);

        Adb("connect " + _device);
        Adb("-s " + _device + " shell rm -rf " + Remote);
        Adb("-s " + _device + " push \"" + dir + "\" " + Remote);
        string r = Adb("-s " + _device + " shell sh " + Remote + "/run.sh");
        Log("pasted " + text.Length + " chars" + (r.Trim().Length > 0 ? " | " + r.Trim() : ""));
        try { Directory.Delete(dir, true); } catch { }
    }

    static string Adb(string args)
    {
        var psi = new ProcessStartInfo(_adb, args)
        {
            UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardOutput = true, RedirectStandardError = true
        };
        using (var p = Process.Start(psi))
        {
            string o = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd();
            p.WaitForExit(120000);
            return o;
        }
    }

    static void Log(string msg)
    {
        if (string.IsNullOrEmpty(_log)) return;
        try { File.AppendAllText(_log, DateTime.Now.ToString("s") + " " + msg + Environment.NewLine); } catch { }
    }
}
