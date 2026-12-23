param(
    [ValidateSet("info", "capture", "hover", "click", "drag", "scroll", "keys", "window", "get-path", "find-text", "wait", "ui-tree", "open-url", "clean")]
    [string]$Mode = "capture",

    [string]$Url = "",
    [switch]$FocusWindow,

    [ValidateSet("auto", "explorer", "ctrl-l", "visual")]
    [string]$PathMethod = "auto",

    [ValidateSet("focus", "restore", "minimize", "maximize", "locate-buttons", "close")]
    [string]$WindowAction = "focus",
    [switch]$IncludeMinimized,

    [int]$X = [int]::MinValue,
    [int]$Y = [int]::MinValue,
    [int]$EndX = [int]::MinValue,
    [int]$EndY = [int]::MinValue,
    [switch]$RelativeToCursor,
    [switch]$WindowRelative,

    [ValidateSet("left", "right", "middle")]
    [string]$Button = "left",
    [switch]$Double,
    [switch]$Triple,
    [switch]$SelectAll,
    [switch]$CopyAfter,
    [switch]$DryRun,

    [string]$Shortcut = "",
    [string]$Text = "",
    [string]$PasteText = "",
    [switch]$RestoreClipboard,
    [switch]$ReadClipboard,
    [switch]$NoCapture,

    [int]$Delta = 0,

    [string]$Query = "",
    [switch]$Exact,
    [string]$Language = "en-US",
    [switch]$MarkMatches,

    [ValidateSet("change", "text", "text-gone")]
    [string]$WaitFor = "change",
    [int]$TimeoutSec = 15,
    [int]$PollMs = 500,
    [double]$ChangeThreshold = 1.0,
    [switch]$Diff,
    [int]$DiffTolerance = 18,

    [int]$MaxDepth = 5,
    [int]$MaxItems = 120,

    [int]$Monitor = -1,
    [switch]$AllMonitors,
    [string]$WindowTitle = "",

    [int]$PreClickDelayMs = 120,
    [int]$DelayMs = 700,
    [int]$Steps = 8,
    [int]$CropSize = 900,
    [switch]$NoCrop,
    [switch]$Grid,
    [int]$GridStep = 200,
    [switch]$MarkCursor,
    [switch]$RestoreCursor,

    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "runtime.ps1")
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

$script:WfEnv = @{}
$script:EnvFilePath = Join-Path (Split-Path -Path $PSScriptRoot -Parent) ".env"
if (Test-Path -LiteralPath $script:EnvFilePath) {
    foreach ($rawLine in (Get-Content -LiteralPath $script:EnvFilePath -ErrorAction SilentlyContinue)) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) { continue }
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$') {
            $k = $Matches[1].Trim()
            $v = $Matches[2].Trim()
            if (($v.StartsWith('"') -and $v.EndsWith('"') -and $v.Length -ge 2) -or ($v.StartsWith("'") -and $v.EndsWith("'") -and $v.Length -ge 2)) {
                $v = $v.Substring(1, $v.Length - 2)
            }
            $script:WfEnv[$k] = $v
        }
    }
}

function Get-WfEnv([string]$key, [string]$defaultVal = "") {
    if ($script:WfEnv.ContainsKey($key) -and -not [string]::IsNullOrWhiteSpace($script:WfEnv[$key])) {
        return $script:WfEnv[$key]
    }
    $procVal = [Environment]::GetEnvironmentVariable($key)
    if (-not [string]::IsNullOrWhiteSpace($procVal)) { return $procVal }
    return $defaultVal
}

if (-not $PSBoundParameters.ContainsKey("DelayMs")) {
    $v = Get-WfEnv "WEBFLY3R_DEFAULT_DELAY_MS"; if ($v -match '^\d+$') { $DelayMs = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("PreClickDelayMs")) {
    $v = Get-WfEnv "WEBFLY3R_PRE_CLICK_DELAY_MS"; if ($v -match '^\d+$') { $PreClickDelayMs = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("TimeoutSec")) {
    $v = Get-WfEnv "WEBFLY3R_WAIT_TIMEOUT_SEC"; if ($v -match '^\d+$') { $TimeoutSec = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("PollMs")) {
    $v = Get-WfEnv "WEBFLY3R_POLL_MS"; if ($v -match '^\d+$') { $PollMs = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("GridStep")) {
    $v = Get-WfEnv "WEBFLY3R_GRID_STEP"; if ($v -match '^\d+$') { $GridStep = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("CropSize")) {
    $v = Get-WfEnv "WEBFLY3R_CROP_SIZE"; if ($v -match '^\d+$') { $CropSize = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("DiffTolerance")) {
    $v = Get-WfEnv "WEBFLY3R_DIFF_TOLERANCE"; if ($v -match '^\d+$') { $DiffTolerance = [int]$v }
}
if (-not $PSBoundParameters.ContainsKey("Language")) {
    $v = Get-WfEnv "WEBFLY3R_OCR_LANGUAGE"; if (-not [string]::IsNullOrWhiteSpace($v)) { $Language = $v }
}
if (-not $PSBoundParameters.ContainsKey("OutDir")) {
    $v = Get-WfEnv "WEBFLY3R_OUT_DIR"; if (-not [string]::IsNullOrWhiteSpace($v)) { $OutDir = $v }
}

if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Get-WfDefaultOutputDir "screen"
}

if ($Mode -eq "clean") {
    $removed = Clear-WfGeneratedImages -Path $OutDir -Root (Get-WfDefaultOutputDir "screen") -Pattern '^(capture|find_text|window_buttons|wait_full|hover_(full|crop|diff)|click_(full|crop|diff)|drag_(full|crop|diff)|keys_(full|crop|diff)|scroll_(full|crop|diff)|address_bar)_\d{8}_\d{6}_\d{3}\.png$|^ocr_scan_[0-9a-f]{8}\.png$' -AllowRoot
    [PSCustomObject]@{
        mode    = "clean"
        outDir  = $OutDir
        removed = $removed
    } | ConvertTo-Json -Depth 4
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$win32Code = @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class WebFly3rNativeV2
{
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    public class WindowInfo
    {
        public long Handle;
        public string Title;
        public int Left;
        public int Top;
        public int Width;
        public int Height;
        public bool Minimized;
    }

    public class DiffResult
    {
        public bool HasChange;
        public long ChangedPixels;
        public long TotalPixels;
        public double ChangedPercent;
        public int MinX;
        public int MinY;
        public int MaxX;
        public int MaxY;
    }

    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern void mouse_event(uint dwFlags, int dx, int dy, uint dwData, UIntPtr dwExtraInfo);

    [DllImport("user32.dll")]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    [DllImport("user32.dll")]
    private static extern short VkKeyScanW(char ch);

    [StructLayout(LayoutKind.Sequential)]
    private struct INPUT
    {
        public uint type;
        public InputUnion u;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct InputUnion
    {
        [FieldOffset(0)] public KEYBDINPUT ki;
        [FieldOffset(0)] public MOUSEINPUT mi;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MOUSEINPUT
    {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KEYBDINPUT
    {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    private const uint KEYEVENTF_KEYUP = 0x0002;
    private const uint KEYEVENTF_UNICODE = 0x0004;
    private const byte VK_SHIFT = 0x10;
    private const byte VK_CONTROL = 0x11;
    private const byte VK_MENU = 0x12;
    private const byte VK_LWIN = 0x5B;

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    public static bool ForceForegroundWindow(IntPtr hWnd)
    {
        if (hWnd == IntPtr.Zero) return false;
        if (IsIconic(hWnd)) ShowWindow(hWnd, 9);

        IntPtr fg = GetForegroundWindow();
        if (fg == hWnd) return true;

        uint fgPid, targetPid;
        uint fgThread = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out fgPid) : 0;
        uint targetThread = GetWindowThreadProcessId(hWnd, out targetPid);
        uint curThread = GetCurrentThreadId();

        bool attachedFg = false;
        bool attachedTarget = false;
        try
        {
            if (fgThread != 0 && fgThread != curThread)
                attachedFg = AttachThreadInput(curThread, fgThread, true);
            if (targetThread != 0 && targetThread != curThread)
                attachedTarget = AttachThreadInput(curThread, targetThread, true);

            // Brief Alt key tap unlocks Windows foreground lock cleanly
            keybd_event(VK_MENU, 0, 0, UIntPtr.Zero);
            keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);

            BringWindowToTop(hWnd);
            ShowWindow(hWnd, 5);
            SetForegroundWindow(hWnd);
        }
        finally
        {
            if (attachedTarget) AttachThreadInput(curThread, targetThread, false);
            if (attachedFg) AttachThreadInput(curThread, fgThread, false);
        }

        return GetForegroundWindow() == hWnd;
    }

    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out RECT pvAttribute, int cbAttribute);

    public static void EnableDpiAwareness()
    {
        try
        {
            if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
            {
                SetProcessDPIAware();
            }
        }
        catch
        {
            try { SetProcessDPIAware(); } catch { }
        }
    }

    private static void GetButtonFlags(string button, out uint downFlag, out uint upFlag)
    {
        switch ((button ?? "left").ToLowerInvariant())
        {
            case "right":
                downFlag = 0x0008;
                upFlag = 0x0010;
                break;
            case "middle":
                downFlag = 0x0020;
                upFlag = 0x0040;
                break;
            default:
                downFlag = 0x0002;
                upFlag = 0x0004;
                break;
        }
    }

    public static void ClickMouse(string button, int clickCount)
    {
        uint downFlag, upFlag;
        GetButtonFlags(button, out downFlag, out upFlag);
        int count = clickCount < 1 ? 1 : clickCount;
        for (int i = 0; i < count; i++)
        {
            mouse_event(downFlag, 0, 0, 0, UIntPtr.Zero);
            Thread.Sleep(35);
            mouse_event(upFlag, 0, 0, 0, UIntPtr.Zero);
            if (i + 1 < count)
            {
                Thread.Sleep(55);
            }
        }
    }

    public static void MouseDown(string button)
    {
        uint downFlag, upFlag;
        GetButtonFlags(button, out downFlag, out upFlag);
        mouse_event(downFlag, 0, 0, 0, UIntPtr.Zero);
    }

    public static void MouseUp(string button)
    {
        uint downFlag, upFlag;
        GetButtonFlags(button, out downFlag, out upFlag);
        mouse_event(upFlag, 0, 0, 0, UIntPtr.Zero);
    }

    public static void ScrollWheel(int delta)
    {
        mouse_event(0x0800, 0, 0, unchecked((uint)delta), UIntPtr.Zero);
    }

    private static byte ResolveKeyVk(string token)
    {
        string k = (token ?? "").Trim().ToLowerInvariant();
        if (k.Length == 1)
        {
            char c = char.ToUpperInvariant(k[0]);
            if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))
                return (byte)c;
        }
        switch (k)
        {
            case "ctrl": case "control": return VK_CONTROL;
            case "shift": return VK_SHIFT;
            case "alt": return VK_MENU;
            case "win": case "lwin": return VK_LWIN;
            case "enter": case "return": return 0x0D;
            case "tab": return 0x09;
            case "esc": case "escape": return 0x1B;
            case "space": return 0x20;
            case "backspace": case "bs": return 0x08;
            case "delete": case "del": return 0x2E;
            case "insert": case "ins": return 0x2D;
            case "home": return 0x24;
            case "end": return 0x23;
            case "pageup": case "pgup": return 0x21;
            case "pagedown": case "pgdn": return 0x22;
            case "left": return 0x25;
            case "up": return 0x26;
            case "right": return 0x27;
            case "down": return 0x28;
            case "f1": return 0x70;
            case "f2": return 0x71;
            case "f3": return 0x72;
            case "f4": return 0x73;
            case "f5": return 0x74;
            case "f6": return 0x75;
            case "f7": return 0x76;
            case "f8": return 0x77;
            case "f9": return 0x78;
            case "f10": return 0x79;
            case "f11": return 0x7A;
            case "f12": return 0x7B;
            default:
                throw new ArgumentException("Unsupported key token in shortcut: '" + token + "'");
        }
    }

    public static void SendShortcut(string shortcut)
    {
        if (string.IsNullOrWhiteSpace(shortcut)) return;
        string[] parts = shortcut.Split(new[] { '+' }, StringSplitOptions.RemoveEmptyEntries);
        var vks = new List<byte>();
        foreach (string p in parts)
        {
            vks.Add(ResolveKeyVk(p));
        }
        for (int i = 0; i < vks.Count; i++)
        {
            keybd_event(vks[i], 0, 0, UIntPtr.Zero);
            Thread.Sleep(25);
        }
        Thread.Sleep(35);
        for (int i = vks.Count - 1; i >= 0; i--)
        {
            keybd_event(vks[i], 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
            Thread.Sleep(20);
        }
    }

    private static void SendUnicodeChar(char ch)
    {
        var inputs = new INPUT[2];
        inputs[0].type = 1;
        inputs[0].u.ki.wVk = 0;
        inputs[0].u.ki.wScan = (ushort)ch;
        inputs[0].u.ki.dwFlags = KEYEVENTF_UNICODE;
        inputs[1].type = 1;
        inputs[1].u.ki.wVk = 0;
        inputs[1].u.ki.wScan = (ushort)ch;
        inputs[1].u.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
        SendInput(2, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void TypeText(string text)
    {
        if (string.IsNullOrEmpty(text)) return;
        foreach (char ch in text)
        {
            if (ch == '\r') continue;
            if (ch == '\n')
            {
                keybd_event(0x0D, 0, 0, UIntPtr.Zero);
                Thread.Sleep(15);
                keybd_event(0x0D, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
                Thread.Sleep(15);
                continue;
            }

            short vkScan = (ch <= 127) ? VkKeyScanW(ch) : (short)-1;
            if (vkScan != -1)
            {
                byte vk = (byte)(vkScan & 0xFF);
                byte shiftState = (byte)((vkScan >> 8) & 0xFF);
                bool needShift = (shiftState & 1) != 0;
                bool needCtrl = (shiftState & 2) != 0;
                bool needAlt = (shiftState & 4) != 0;

                if (needShift) keybd_event(VK_SHIFT, 0, 0, UIntPtr.Zero);
                if (needCtrl) keybd_event(VK_CONTROL, 0, 0, UIntPtr.Zero);
                if (needAlt) keybd_event(VK_MENU, 0, 0, UIntPtr.Zero);

                keybd_event(vk, 0, 0, UIntPtr.Zero);
                Thread.Sleep(12);
                keybd_event(vk, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);

                if (needAlt) keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
                if (needCtrl) keybd_event(VK_CONTROL, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
                if (needShift) keybd_event(VK_SHIFT, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
            }
            else
            {
                SendUnicodeChar(ch);
            }
            Thread.Sleep(15);
        }
    }

    public static DiffResult ComputeDiff(Bitmap beforeBmp, Bitmap afterBmp, int tolerance)
    {
        var res = new DiffResult();
        if (beforeBmp == null || afterBmp == null) return res;
        int w = Math.Min(beforeBmp.Width, afterBmp.Width);
        int h = Math.Min(beforeBmp.Height, afterBmp.Height);
        if (w <= 0 || h <= 0) return res;

        Rectangle rect = new Rectangle(0, 0, w, h);
        BitmapData bd1 = beforeBmp.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        BitmapData bd2 = afterBmp.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        try
        {
            int stride1 = bd1.Stride;
            int stride2 = bd2.Stride;
            byte[] buf1 = new byte[stride1 * h];
            byte[] buf2 = new byte[stride2 * h];
            Marshal.Copy(bd1.Scan0, buf1, 0, buf1.Length);
            Marshal.Copy(bd2.Scan0, buf2, 0, buf2.Length);

            long changed = 0;
            int minX = w, minY = h, maxX = -1, maxY = -1;
            int tol = tolerance < 1 ? 1 : tolerance;

            for (int y = 0; y < h; y++)
            {
                int row1 = y * stride1;
                int row2 = y * stride2;
                for (int x = 0; x < w; x++)
                {
                    int idx1 = row1 + (x * 4);
                    int idx2 = row2 + (x * 4);
                    int db = Math.Abs(buf1[idx1] - buf2[idx2]);
                    int dg = Math.Abs(buf1[idx1 + 1] - buf2[idx2 + 1]);
                    int dr = Math.Abs(buf1[idx1 + 2] - buf2[idx2 + 2]);
                    if (db > tol || dg > tol || dr > tol)
                    {
                        changed++;
                        if (x < minX) minX = x;
                        if (x > maxX) maxX = x;
                        if (y < minY) minY = y;
                        if (y > maxY) maxY = y;
                    }
                }
            }

            res.TotalPixels = (long)w * h;
            res.ChangedPixels = changed;
            res.ChangedPercent = res.TotalPixels > 0 ? Math.Round((changed * 100.0) / res.TotalPixels, 3) : 0.0;
            res.HasChange = changed > 0;
            if (changed > 0)
            {
                res.MinX = minX;
                res.MinY = minY;
                res.MaxX = maxX;
                res.MaxY = maxY;
            }
        }
        finally
        {
            beforeBmp.UnlockBits(bd1);
            afterBmp.UnlockBits(bd2);
        }
        return res;
    }

    public static List<WindowInfo> GetVisibleWindows(bool includeMinimized)
    {
        var result = new List<WindowInfo>();
        EnumWindows((hWnd, lParam) =>
        {
            if (!IsWindowVisible(hWnd))
                return true;

            bool iconic = IsIconic(hWnd);
            if (iconic && !includeMinimized)
                return true;

            int len = GetWindowTextLength(hWnd);
            if (len <= 0)
                return true;

            var sb = new StringBuilder(len + 1);
            GetWindowText(hWnd, sb, sb.Capacity);
            string title = sb.ToString().Trim();
            if (string.IsNullOrEmpty(title))
                return true;

            if (title == "PopupHost" || title == "Program Manager" || title == "Windows Input Experience")
                return true;

            RECT rect;
            const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
            int hr = -1;
            try
            {
                hr = DwmGetWindowAttribute(hWnd, DWMWA_EXTENDED_FRAME_BOUNDS, out rect, Marshal.SizeOf(typeof(RECT)));
            }
            catch
            {
                rect = new RECT();
            }
            if (hr != 0)
            {
                if (!GetWindowRect(hWnd, out rect))
                    return true;
            }

            int w = rect.Right - rect.Left;
            int h = rect.Bottom - rect.Top;
            if (!iconic && (w < 120 || h < 80))
                return true;

            result.Add(new WindowInfo
            {
                Handle = hWnd.ToInt64(),
                Title = title,
                Left = rect.Left,
                Top = rect.Top,
                Width = w,
                Height = h,
                Minimized = iconic
            });
            return true;
        }, IntPtr.Zero);
        return result;
    }

    public static bool GetWindowBounds(long handle, out RECT rect)
    {
        IntPtr hWnd = new IntPtr(handle);
        const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
        try
        {
            if (DwmGetWindowAttribute(hWnd, DWMWA_EXTENDED_FRAME_BOUNDS, out rect, Marshal.SizeOf(typeof(RECT))) == 0)
                return true;
        }
        catch { }
        return GetWindowRect(hWnd, out rect);
    }
}
"@

if (-not ("WebFly3rNativeV2" -as [type])) {
    Add-Type -TypeDefinition $win32Code -Language CSharp -ReferencedAssemblies @("System.Drawing")
}

[WebFly3rNativeV2]::EnableDpiAwareness()

function Get-MonitorsInfo {
    $screens = [System.Windows.Forms.Screen]::AllScreens
    $list = @()
    for ($i = 0; $i -lt $screens.Length; $i++) {
        $s = $screens[$i]
        $list += [PSCustomObject]@{
            index   = $i
            device  = $s.DeviceName
            primary = $s.Primary
            left    = $s.Bounds.Left
            top     = $s.Bounds.Top
            width   = $s.Bounds.Width
            height  = $s.Bounds.Height
        }
    }
    return $list
}

function Find-MatchingWindow([string]$query, [bool]$includeMin = $false) {
    if ([string]::IsNullOrWhiteSpace($query)) { return $null }
    $wins = [WebFly3rNativeV2]::GetVisibleWindows($includeMin)
    foreach ($w in $wins) {
        if ($w.Title.IndexOf($query, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            return $w
        }
    }
    return $null
}

function Resolve-TargetCoords([int]$inX, [int]$inY, $origPoint, $win) {
    $tx = $inX
    $ty = $inY
    if ($RelativeToCursor) {
        $tx = $origPoint.X + $inX
        $ty = $origPoint.Y + $inY
    }
    elseif ($WindowRelative) {
        if ($null -eq $win) {
            throw "-WindowRelative requires -WindowTitle."
        }
        $tx = $win.Left + $inX
        $ty = $win.Top + $inY
    }
    return @($tx, $ty)
}

function Move-CursorSmooth([int]$startX, [int]$startY, [int]$endX, [int]$endY, [int]$moveSteps) {
    if ($moveSteps -lt 1) { $moveSteps = 1 }
    for ($i = 1; $i -le $moveSteps; $i++) {
        $nx = [int][Math]::Round($startX + (($endX - $startX) * ($i / [double]$moveSteps)))
        $ny = [int][Math]::Round($startY + (($endY - $startY) * ($i / [double]$moveSteps)))
        [void][WebFly3rNativeV2]::SetCursorPos($nx, $ny)
        if ($i -lt $moveSteps) {
            Start-Sleep -Milliseconds 15
        }
    }
    [WebFly3rNativeV2]::mouse_event(0x0001, 0, 0, 0, [UIntPtr]::Zero)
}

function Capture-Bitmap([int]$Left, [int]$Top, [int]$Width, [int]$Height) {
    if ($Width -le 0 -or $Height -le 0) {
        throw "Invalid capture bounds: ${Width}x${Height}"
    }
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.CopyFromScreen($Left, $Top, 0, 0, (New-Object System.Drawing.Size($Width, $Height)), [System.Drawing.CopyPixelOperation]::SourceCopy)
    }
    finally {
        $g.Dispose()
    }
    return $bmp
}

function Save-BitmapWithOverlays {
    param(
        [System.Drawing.Bitmap]$SourceBmp,
        [int]$Left,
        [int]$Top,
        [string]$FilePath,
        [bool]$DrawGrid,
        [int]$Step,
        [bool]$DrawMarker,
        [int]$MarkerX,
        [int]$MarkerY,
        $MatchBoxes = $null
    )

    $Width = $SourceBmp.Width
    $Height = $SourceBmp.Height
    $bmp = New-Object System.Drawing.Bitmap($SourceBmp)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        if ($DrawGrid) {
            if ($Step -lt 50) { $Step = 50 }
            $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 255, 60, 60), 1)
            $font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
            $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(190, 0, 0, 0))
            $fgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 230, 80))

            try {
                $firstX = [int]([Math]::Ceiling($Left / $Step) * $Step)
                for ($absX = $firstX; $absX -lt ($Left + $Width); $absX += $Step) {
                    $localX = $absX - $Left
                    $g.DrawLine($pen, $localX, 0, $localX, $Height)
                    $label = "$absX"
                    $sz = $g.MeasureString($label, $font)
                    $g.FillRectangle($bgBrush, $localX + 2, 2, $sz.Width, $sz.Height)
                    $g.DrawString($label, $font, $fgBrush, $localX + 2, 2)
                }

                $firstY = [int]([Math]::Ceiling($Top / $Step) * $Step)
                for ($absY = $firstY; $absY -lt ($Top + $Height); $absY += $Step) {
                    $localY = $absY - $Top
                    $g.DrawLine($pen, 0, $localY, $Width, $localY)
                    $label = "$absY"
                    $sz = $g.MeasureString($label, $font)
                    $g.FillRectangle($bgBrush, 2, $localY + 2, $sz.Width, $sz.Height)
                    $g.DrawString($label, $font, $fgBrush, 2, $localY + 2)
                }
            }
            finally {
                $pen.Dispose()
                $font.Dispose()
                $bgBrush.Dispose()
                $fgBrush.Dispose()
            }
        }

        if ($null -ne $MatchBoxes -and $MatchBoxes.Count -gt 0) {
            $boxPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 0, 230, 80), 2)
            try {
                foreach ($mb in $MatchBoxes) {
                    $bx = $mb.bounds.left - $Left
                    $by = $mb.bounds.top - $Top
                    $g.DrawRectangle($boxPen, $bx, $by, $mb.bounds.width, $mb.bounds.height)
                }
            }
            finally {
                $boxPen.Dispose()
            }
        }

        if ($DrawMarker) {
            $mx = $MarkerX - $Left
            $my = $MarkerY - $Top
            if ($mx -ge 0 -and $mx -lt $Width -and $my -ge 0 -and $my -lt $Height) {
                $mPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(220, 0, 220, 255), 2)
                try {
                    $g.DrawEllipse($mPen, $mx - 12, $my - 12, 24, 24)
                }
                finally {
                    $mPen.Dispose()
                }
            }
        }

        $bmp.Save($FilePath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

function Save-RegionCapture {
    param(
        [int]$Left,
        [int]$Top,
        [int]$Width,
        [int]$Height,
        [string]$FilePath,
        [bool]$DrawGrid,
        [int]$Step,
        [bool]$DrawMarker,
        [int]$MarkerX,
        [int]$MarkerY
    )
    $bmp = Capture-Bitmap -Left $Left -Top $Top -Width $Width -Height $Height
    try {
        Save-BitmapWithOverlays -SourceBmp $bmp -Left $Left -Top $Top -FilePath $FilePath `
            -DrawGrid:$DrawGrid -Step $Step -DrawMarker:$DrawMarker -MarkerX $MarkerX -MarkerY $MarkerY
    }
    finally {
        $bmp.Dispose()
    }
}

function Save-CropFromBitmap([System.Drawing.Bitmap]$srcBmp, [int]$capL, [int]$capT, [int]$cropL, [int]$cropT, [int]$cropW, [int]$cropH, [string]$filePath) {
    $localX = [Math]::Max(0, $cropL - $capL)
    $localY = [Math]::Max(0, $cropT - $capT)
    $w = [Math]::Min($srcBmp.Width - $localX, $cropW)
    $h = [Math]::Min($srcBmp.Height - $localY, $cropH)
    if ($w -lt 20 -or $h -lt 20) { return $null }
    $rect = New-Object System.Drawing.Rectangle($localX, $localY, $w, $h)
    $sub = $srcBmp.Clone($rect, $srcBmp.PixelFormat)
    try {
        $sub.Save($filePath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $sub.Dispose()
    }
    return [PSCustomObject]@{ left = $capL + $localX; top = $capT + $localY; width = $w; height = $h }
}

function Save-CropAroundCursor([int]$capL, [int]$capT, [int]$capW, [int]$capH, [int]$cx, [int]$cy, [string]$prefix, [string]$ts) {
    if ($NoCrop -or $CropSize -le 0) {
        return @{ path = $null; bounds = $null }
    }
    $half = [int]($CropSize / 2)
    $cLeft = [Math]::Max($capL, $cx - $half)
    $cTop = [Math]::Max($capT, $cy - $half)
    $cRight = [Math]::Min($capL + $capW, $cLeft + $CropSize)
    $cBottom = [Math]::Min($capT + $capH, $cTop + $CropSize)
    $cWidth = $cRight - $cLeft
    $cHeight = $cBottom - $cTop

    if ($cWidth -lt 100 -or $cHeight -lt 100) {
        return @{ path = $null; bounds = $null }
    }

    $cropPath = Join-Path $OutDir "${prefix}_crop_${ts}.png"
    Save-RegionCapture `
        -Left $cLeft -Top $cTop -Width $cWidth -Height $cHeight `
        -FilePath $cropPath -DrawGrid:$false -Step $GridStep `
        -DrawMarker:$MarkCursor.IsPresent -MarkerX $cx -MarkerY $cy

    return @{
        path   = $cropPath
        bounds = [PSCustomObject]@{ left = $cLeft; top = $cTop; width = $cWidth; height = $cHeight }
    }
}

function Build-DiffOutput($beforeBmp, $afterBmp, [int]$capL, [int]$capT, [string]$prefix, [string]$ts) {
    if ($null -eq $beforeBmp -or $null -eq $afterBmp) { return $null }
    $d = [WebFly3rNativeV2]::ComputeDiff($beforeBmp, $afterBmp, $DiffTolerance)
    $diffCropPath = $null
    $diffBounds = $null
    if ($d.HasChange) {
        $pad = 40
        $dl = [Math]::Max(0, $d.MinX - $pad)
        $dt = [Math]::Max(0, $d.MinY - $pad)
        $dr = [Math]::Min($afterBmp.Width, $d.MaxX + $pad + 1)
        $db = [Math]::Min($afterBmp.Height, $d.MaxY + $pad + 1)
        $dw = $dr - $dl
        $dh = $db - $dt
        if ($dw -ge 20 -and $dh -ge 20) {
            $diffCropPath = Join-Path $OutDir "${prefix}_diff_${ts}.png"
            $diffBounds = Save-CropFromBitmap -srcBmp $afterBmp -capL $capL -capT $capT -cropL ($capL + $dl) -cropT ($capT + $dt) -cropW $dw -cropH $dh -filePath $diffCropPath
        }
    }
    return [PSCustomObject]@{
        changed        = $d.HasChange
        changedPercent = $d.ChangedPercent
        changedPixels  = $d.ChangedPixels
        diffBounds     = $diffBounds
        diffCropImage  = $diffCropPath
    }
}

$script:WinRtOcrInitialized = $false
$script:WinRtAsTaskGeneric = $null
$script:WinRtOcrEngine = $null

function Initialize-WinRtOcr([string]$langTag) {
    if ($script:WinRtOcrInitialized) { return }
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
    $null = [Windows.Storage.FileAccessMode, Windows.Storage, ContentType = WindowsRuntime]
    $null = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
    $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
    $null = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
    $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
    $null = [Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType = WindowsRuntime]
    $null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]

    $script:WinRtAsTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and
        $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    })[0]

    $engine = $null
    if (-not [string]::IsNullOrWhiteSpace($langTag)) {
        $langObj = [Windows.Globalization.Language]::new($langTag)
        if ([Windows.Media.Ocr.OcrEngine]::IsLanguageSupported($langObj)) {
            $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($langObj)
        }
    }
    if ($null -eq $engine) {
        $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    }
    if ($null -eq $engine) {
        throw "Could not initialize Windows OCR engine."
    }
    $script:WinRtOcrEngine = $engine
    $script:WinRtOcrInitialized = $true
}

function Await-WinRT($WinRtTask, [Type]$ResultType) {
    $asTask = $script:WinRtAsTaskGeneric.MakeGenericMethod($ResultType)
    $netTask = $asTask.Invoke($null, @($WinRtTask))
    $netTask.Wait(-1) | Out-Null
    return $netTask.Result
}

function Find-OcrMatchesInBitmap {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [int]$CapLeft,
        [int]$CapTop,
        [string]$SearchQuery,
        [bool]$ExactMatch,
        [string]$LangTag
    )

    Initialize-WinRtOcr -langTag $LangTag
    $tmpFile = Join-Path $OutDir ("ocr_scan_" + [Guid]::NewGuid().ToString("N").Substring(0, 8) + ".png")
    $Bitmap.Save($tmpFile, [System.Drawing.Imaging.ImageFormat]::Png)
    try {
        $storageFile = Await-WinRT ([Windows.Storage.StorageFile]::GetFileFromPathAsync($tmpFile)) ([Windows.Storage.StorageFile])
        $stream = Await-WinRT ($storageFile.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
        try {
            $decoder = Await-WinRT ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
            $softBmp = Await-WinRT ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
            try {
                $ocrRes = Await-WinRT ($script:WinRtOcrEngine.RecognizeAsync($softBmp)) ([Windows.Media.Ocr.OcrResult])
            }
            finally {
                $softBmp.Dispose()
            }
        }
        finally {
            $stream.Dispose()
        }
    }
    finally {
        if (Test-Path $tmpFile) { Remove-Item -Path $tmpFile -Force -ErrorAction SilentlyContinue }
    }

    $q = ($SearchQuery + "").Trim()
    $qTokens = @($q -split '\s+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $matches = @()

    foreach ($ln in $ocrRes.Lines) {
        $words = @($ln.Words)
        if ($words.Count -eq 0) { continue }
        $lineMatched = $false

        if ($qTokens.Count -eq 1) {
            $qt = $qTokens[0]
            foreach ($w in $words) {
                $ok = if ($ExactMatch) {
                    $w.Text.Equals($qt, [System.StringComparison]::OrdinalIgnoreCase)
                }
                else {
                    $w.Text.IndexOf($qt, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
                }
                if ($ok) {
                    $lineMatched = $true
                    $bx = $CapLeft + [int][Math]::Round($w.BoundingRect.X)
                    $by = $CapTop + [int][Math]::Round($w.BoundingRect.Y)
                    $bw = [int][Math]::Round($w.BoundingRect.Width)
                    $bh = [int][Math]::Round($w.BoundingRect.Height)
                    $matches += [PSCustomObject]@{
                        matchedText = $w.Text
                        lineText    = $ln.Text
                        centerX     = [int][Math]::Round($bx + ($bw / 2.0))
                        centerY     = [int][Math]::Round($by + ($bh / 2.0))
                        bounds      = [PSCustomObject]@{ left = $bx; top = $by; width = $bw; height = $bh }
                    }
                }
            }
        }
        elseif ($qTokens.Count -gt 1 -and $words.Count -ge $qTokens.Count) {
            for ($i = 0; $i -le ($words.Count - $qTokens.Count); $i++) {
                $allOk = $true
                for ($j = 0; $j -lt $qTokens.Count; $j++) {
                    $wt = $words[$i + $j].Text
                    $qt = $qTokens[$j]
                    $tokOk = if ($ExactMatch) {
                        $wt.Equals($qt, [System.StringComparison]::OrdinalIgnoreCase)
                    }
                    else {
                        $wt.IndexOf($qt, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
                    }
                    if (-not $tokOk) { $allOk = $false; break }
                }
                if ($allOk) {
                    $lineMatched = $true
                    $minX = [double]::MaxValue; $minY = [double]::MaxValue
                    $maxX = [double]::MinValue; $maxY = [double]::MinValue
                    $parts = @()
                    for ($j = 0; $j -lt $qTokens.Count; $j++) {
                        $r = $words[$i + $j].BoundingRect
                        $parts += $words[$i + $j].Text
                        if ($r.X -lt $minX) { $minX = $r.X }
                        if ($r.Y -lt $minY) { $minY = $r.Y }
                        if (($r.X + $r.Width) -gt $maxX) { $maxX = $r.X + $r.Width }
                        if (($r.Y + $r.Height) -gt $maxY) { $maxY = $r.Y + $r.Height }
                    }
                    $bx = $CapLeft + [int][Math]::Round($minX)
                    $by = $CapTop + [int][Math]::Round($minY)
                    $bw = [int][Math]::Round($maxX - $minX)
                    $bh = [int][Math]::Round($maxY - $minY)
                    $matches += [PSCustomObject]@{
                        matchedText = ($parts -join " ")
                        lineText    = $ln.Text
                        centerX     = [int][Math]::Round($bx + ($bw / 2.0))
                        centerY     = [int][Math]::Round($by + ($bh / 2.0))
                        bounds      = [PSCustomObject]@{ left = $bx; top = $by; width = $bw; height = $bh }
                    }
                }
            }
        }

        if (-not $lineMatched -and -not $ExactMatch -and $ln.Text.IndexOf($q, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $minX = [double]::MaxValue; $minY = [double]::MaxValue
            $maxX = [double]::MinValue; $maxY = [double]::MinValue
            foreach ($w in $words) {
                $r = $w.BoundingRect
                if ($r.X -lt $minX) { $minX = $r.X }
                if ($r.Y -lt $minY) { $minY = $r.Y }
                if (($r.X + $r.Width) -gt $maxX) { $maxX = $r.X + $r.Width }
                if (($r.Y + $r.Height) -gt $maxY) { $maxY = $r.Y + $r.Height }
            }
            $bx = $CapLeft + [int][Math]::Round($minX)
            $by = $CapTop + [int][Math]::Round($minY)
            $bw = [int][Math]::Round($maxX - $minX)
            $bh = [int][Math]::Round($maxY - $minY)
            $matches += [PSCustomObject]@{
                matchedText = $ln.Text
                lineText    = $ln.Text
                centerX     = [int][Math]::Round($bx + ($bw / 2.0))
                centerY     = [int][Math]::Round($by + ($bh / 2.0))
                bounds      = [PSCustomObject]@{ left = $bx; top = $by; width = $bw; height = $bh }
            }
        }
    }

    return @($matches | Sort-Object { $_.centerY }, { $_.centerX })
}

function Resolve-BrowserByName([string]$browserKey) {
    $k = ($browserKey + "").Trim().ToLowerInvariant()
    if ($k -eq "chrome" -or $k -eq "google-chrome") {
        $chromeCandidates = @(
            (Join-Path $env:ProgramFiles "Google\Chrome\Application\chrome.exe"),
            (Join-Path ${env:ProgramFiles(x86)} "Google\Chrome\Application\chrome.exe"),
            (Join-Path $env:LOCALAPPDATA "Google\Chrome\Application\chrome.exe")
        )
        foreach ($c in $chromeCandidates) {
            if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c)) {
                return [PSCustomObject]@{ name = "Google Chrome"; exe = $c; windowHint = "Google Chrome" }
            }
        }
        $cmdChrome = Get-Command chrome.exe -ErrorAction SilentlyContinue
        if ($null -ne $cmdChrome) {
            return [PSCustomObject]@{ name = "Google Chrome"; exe = $cmdChrome.Source; windowHint = "Google Chrome" }
        }
    }
    elseif ($k -eq "edge" -or $k -eq "msedge") {
        $edgeCandidates = @(
            (Join-Path ${env:ProgramFiles(x86)} "Microsoft\Edge\Application\msedge.exe"),
            (Join-Path $env:ProgramFiles "Microsoft\Edge\Application\msedge.exe"),
            (Join-Path $env:LOCALAPPDATA "Microsoft\Edge\Application\msedge.exe")
        )
        foreach ($e in $edgeCandidates) {
            if (-not [string]::IsNullOrWhiteSpace($e) -and (Test-Path -LiteralPath $e)) {
                return [PSCustomObject]@{ name = "Microsoft Edge"; exe = $e; windowHint = "Edge" }
            }
        }
        $cmdEdge = Get-Command msedge.exe -ErrorAction SilentlyContinue
        if ($null -ne $cmdEdge) {
            return [PSCustomObject]@{ name = "Microsoft Edge"; exe = $cmdEdge.Source; windowHint = "Edge" }
        }
    }
    return $null
}

function Resolve-PreferredWindowsBrowser {
    $customExe = Get-WfEnv "WEBFLY3R_BROWSER_PATH"
    if (-not [string]::IsNullOrWhiteSpace($customExe) -and (Test-Path -LiteralPath $customExe)) {
        $hint = [System.IO.Path]::GetFileNameWithoutExtension($customExe)
        return [PSCustomObject]@{ name = "Custom ($hint)"; exe = $customExe; windowHint = $hint }
    }

    $pref = Get-WfEnv "WEBFLY3R_PREFERRED_BROWSER" "chrome"
    $fallback = Get-WfEnv "WEBFLY3R_FALLBACK_BROWSER" "edge"

    foreach ($b in @($pref, $fallback, "chrome", "edge")) {
        if ($b -eq "default") { break }
        $resolved = Resolve-BrowserByName -browserKey $b
        if ($null -ne $resolved) { return $resolved }
    }

    return [PSCustomObject]@{ name = "System Default"; exe = $null; windowHint = "" }
}

function Get-OpenExplorerPaths {
    $list = @()
    try {
        $shell = New-Object -ComObject Shell.Application
        foreach ($w in $shell.Windows()) {
            try {
                $url = [string]$w.LocationURL
                $name = [string]$w.LocationName
                if ([string]::IsNullOrWhiteSpace($url)) { continue }
                $localPath = $url
                if ($url -match '^file:///') {
                    $uri = [System.Uri]$url
                    $localPath = $uri.LocalPath
                }
                $list += [PSCustomObject]@{
                    title       = $name
                    path        = $localPath
                    posixPath   = ($localPath -replace '\\', '/')
                    locationUrl = $url
                    hwnd        = [long]$w.HWND
                }
            }
            catch { }
        }
    }
    catch { }
    return @($list)
}

function Extract-DetectedPaths([string]$text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    $found = New-Object System.Collections.Generic.List[string]
    $patterns = @(
        '[A-Za-z]:[\\/][^\r\n"''<>|\t]+',
        '\\\\[A-Za-z0-9._-]+\\[^\r\n"''<>|\t]+',
        'https?://[^\s"''<>]+',
        '(?:^|[\s"''(])((?:~|/(?:Users|Volumes|Applications|Library|System|home|mnt|media|opt|var|etc|usr|srv|tmp|root|data|datadrive|proc))(?:/[^\s"''<>|)]*)*)'
    )
    foreach ($pat in $patterns) {
        $matches = [regex]::Matches($text, $pat)
        foreach ($m in $matches) {
            $val = if ($m.Groups.Count -gt 1 -and -not [string]::IsNullOrEmpty($m.Groups[1].Value)) { $m.Groups[1].Value } else { $m.Value }
            $val = $val.Trim().TrimEnd(',', ';', '.')
            if (-not [string]::IsNullOrWhiteSpace($val) -and -not $found.Contains($val)) {
                $found.Add($val)
            }
        }
    }
    return $found.ToArray()
}

function Get-ClipboardTextSafe {
    try {
        if ([System.Windows.Forms.Clipboard]::ContainsText()) {
            return [System.Windows.Forms.Clipboard]::GetText()
        }
        return ""
    }
    catch {
        try {
            $t = Get-Clipboard -Raw -ErrorAction SilentlyContinue
            if ($null -eq $t) { return "" }
            return [string]$t
        }
        catch {
            return $null
        }
    }
}

$origPt = New-Object WebFly3rNativeV2+POINT
[void][WebFly3rNativeV2]::GetCursorPos([ref]$origPt)

if ($Mode -eq "info") {
    $monitors = Get-MonitorsInfo
    $wins = [WebFly3rNativeV2]::GetVisibleWindows($IncludeMinimized.IsPresent) | ForEach-Object {
        [PSCustomObject]@{
            title     = $_.Title
            left      = $_.Left
            top       = $_.Top
            width     = $_.Width
            height    = $_.Height
            minimized = $_.Minimized
        }
    }
    [PSCustomObject]@{
        mode     = "info"
        cursor   = [PSCustomObject]@{ x = $origPt.X; y = $origPt.Y }
        monitors = @($monitors)
        windows  = @($wins)
    } | ConvertTo-Json -Depth 5
    exit 0
}

if (-not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
}

if ($Mode -eq "open-url") {
    if ([string]::IsNullOrWhiteSpace($Url)) {
        throw "Mode 'open-url' requires -Url."
    }
    $parsedUrl = $null
    if (-not [Uri]::TryCreate($Url, [UriKind]::Absolute, [ref]$parsedUrl) -or $parsedUrl.Scheme -notin @("http", "https")) {
        throw "Only absolute HTTP or HTTPS URLs are supported."
    }
    $Url = $parsedUrl.AbsoluteUri
    $browser = Resolve-PreferredWindowsBrowser
    if ($null -ne $browser.exe) {
        Start-Process -FilePath $browser.exe -ArgumentList ('"' + $Url + '"')
    }
    else {
        Start-Process $Url
    }

    $waitMs = if ($DelayMs -lt 1500) { 2500 } else { $DelayMs }
    Start-Sleep -Milliseconds $waitMs

    $focusedTitle = $null
    if (-not [string]::IsNullOrWhiteSpace($browser.windowHint)) {
        $win = Find-MatchingWindow -query $browser.windowHint -includeMin $true
        if ($null -ne $win) {
            [void][WebFly3rNativeV2]::ForceForegroundWindow([IntPtr]::new($win.Handle))
            Start-Sleep -Milliseconds 300
            $focusedTitle = $win.Title
        }
    }

    [PSCustomObject]@{
        mode         = "open-url"
        url          = $Url
        browser      = $browser.name
        executable   = $browser.exe
        focusedTitle = $focusedTitle
    } | ConvertTo-Json -Depth 4
    exit 0
}

if ($Mode -eq "window") {
    if ([string]::IsNullOrWhiteSpace($WindowTitle)) {
        throw "Mode 'window' requires -WindowTitle."
    }
    $win = Find-MatchingWindow -query $WindowTitle -includeMin $true
    if ($null -eq $win) {
        throw "No window matched title substring: '$WindowTitle'. Run -Mode info -IncludeMinimized to list windows."
    }

    $hWnd = [IntPtr]::new($win.Handle)
    $ts = Get-Date -Format "yyyyMMdd_HHmmss_fff"

    if (-not $DryRun) {
        switch ($WindowAction) {
            "focus" {
                [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
            }
            "restore" {
                [void][WebFly3rNativeV2]::ShowWindow($hWnd, 9)
                [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
            }
            "minimize" {
                [void][WebFly3rNativeV2]::ShowWindow($hWnd, 6)
            }
            "maximize" {
                [void][WebFly3rNativeV2]::ShowWindow($hWnd, 3)
                [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
            }
            "locate-buttons" {
                [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
            }
            "close" {
                [void][WebFly3rNativeV2]::PostMessage($hWnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
            }
        }
    }

    Start-Sleep -Milliseconds 300

    $rect = New-Object WebFly3rNativeV2+RECT
    $gotRect = [WebFly3rNativeV2]::GetWindowBounds($win.Handle, [ref]$rect)
    $wLeft = if ($gotRect) { $rect.Left } else { $win.Left }
    $wTop = if ($gotRect) { $rect.Top } else { $win.Top }
    $wWidth = if ($gotRect) { $rect.Right - $rect.Left } else { $win.Width }
    $wHeight = if ($gotRect) { $rect.Bottom - $rect.Top } else { $win.Height }

    $buttonsImg = $null
    $buttonsBounds = $null
    if ($WindowAction -eq "locate-buttons" -and $wWidth -gt 0 -and $wHeight -gt 0) {
        $cropW = [Math]::Min(360, $wWidth)
        $cropH = [Math]::Min(140, $wHeight)
        $bLeft = $wLeft + $wWidth - $cropW
        $bTop = $wTop
        $buttonsImg = Join-Path $OutDir "window_buttons_${ts}.png"
        Save-RegionCapture `
            -Left $bLeft -Top $bTop -Width $cropW -Height $cropH `
            -FilePath $buttonsImg -DrawGrid:$true -Step 50 `
            -DrawMarker:$false -MarkerX 0 -MarkerY 0
        $buttonsBounds = [PSCustomObject]@{ left = $bLeft; top = $bTop; width = $cropW; height = $cropH }
    }

    [PSCustomObject]@{
        mode          = "window"
        action        = $WindowAction
        dryRun        = $DryRun.IsPresent
        title         = $win.Title
        bounds        = [PSCustomObject]@{ left = $wLeft; top = $wTop; width = $wWidth; height = $wHeight }
        buttonsImage  = $buttonsImg
        buttonsBounds = $buttonsBounds
    } | ConvertTo-Json -Depth 5
    exit 0
}

if ($Mode -eq "ui-tree") {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $targetHwnd = [IntPtr]::Zero
    $targetTitle = ""

    if (-not [string]::IsNullOrWhiteSpace($WindowTitle)) {
        $win = Find-MatchingWindow -query $WindowTitle -includeMin $false
        if ($null -eq $win) {
            throw "No visible non-minimized window matched title substring: '$WindowTitle'."
        }
        $targetHwnd = [IntPtr]::new($win.Handle)
        $targetTitle = $win.Title
    }
    else {
        $targetHwnd = [WebFly3rNativeV2]::GetForegroundWindow()
    }

    if ($targetHwnd -eq [IntPtr]::Zero) {
        throw "Could not resolve a target window handle for UI Automation."
    }

    $rootElem = [System.Windows.Automation.AutomationElement]::FromHandle($targetHwnd)
    if ([string]::IsNullOrWhiteSpace($targetTitle)) {
        $targetTitle = $rootElem.Current.Name
    }

    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $collected = New-Object System.Collections.Generic.List[object]
    $qLower = ($Query + "").Trim().ToLowerInvariant()

    function Walk-UiaNode($node, [int]$depth) {
        if ($null -eq $node -or $depth -gt $MaxDepth -or $collected.Count -ge $MaxItems) { return }
        try {
            $cur = $node.Current
            $rect = $cur.BoundingRectangle
            $hasRect = (-not $rect.IsEmpty) -and (-not [double]::IsInfinity($rect.Width)) -and ($rect.Width -gt 0) -and ($rect.Height -gt 0)
            $ctrlType = $cur.ControlType.ProgrammaticName -replace '^ControlType\.', ''
            $name = [string]$cur.Name
            $autoId = [string]$cur.AutomationId

            $val = $null
            if ($cur.IsPassword) {
                $val = "[REDACTED_PASSWORD]"
            }
            else {
                $vp = $null
                if ($node.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$vp)) {
                    $rawVal = [string]$vp.Current.Value
                    if ($rawVal.Length -gt 300) { $rawVal = $rawVal.Substring(0, 300) + "..." }
                    $val = $rawVal
                }
            }

            $interesting = (-not [string]::IsNullOrWhiteSpace($name)) -or (-not [string]::IsNullOrWhiteSpace($val)) -or ($ctrlType -in @("Button", "Edit", "ComboBox", "CheckBox", "RadioButton", "TabItem", "MenuItem", "Hyperlink", "ListItem", "TreeItem"))
            $matchesFilter = $true
            if (-not [string]::IsNullOrWhiteSpace($qLower)) {
                $hay = ($name + " " + $autoId + " " + $ctrlType + " " + $val).ToLowerInvariant()
                $matchesFilter = $hay.Contains($qLower)
            }

            if ($interesting -and $matchesFilter -and $hasRect) {
                $bx = [int][Math]::Round($rect.Left)
                $by = [int][Math]::Round($rect.Top)
                $bw = [int][Math]::Round($rect.Width)
                $bh = [int][Math]::Round($rect.Height)
                $collected.Add([PSCustomObject]@{
                    depth        = $depth
                    controlType  = $ctrlType
                    name         = $name
                    automationId = $autoId
                    value        = $val
                    enabled      = $cur.IsEnabled
                    centerX      = [int][Math]::Round($bx + ($bw / 2.0))
                    centerY      = [int][Math]::Round($by + ($bh / 2.0))
                    bounds       = [PSCustomObject]@{ left = $bx; top = $by; width = $bw; height = $bh }
                })
            }
        }
        catch { }

        if ($depth -lt $MaxDepth -and $collected.Count -lt $MaxItems) {
            try {
                $child = $walker.GetFirstChild($node)
                while ($null -ne $child -and $collected.Count -lt $MaxItems) {
                    Walk-UiaNode -node $child -depth ($depth + 1)
                    $child = $walker.GetNextSibling($child)
                }
            }
            catch { }
        }
    }

    Walk-UiaNode -node $rootElem -depth 0

    [PSCustomObject]@{
        mode     = "ui-tree"
        window   = $targetTitle
        query    = $Query
        count    = $collected.Count
        elements = $collected.ToArray()
    } | ConvertTo-Json -Depth 5
    exit 0
}

$matchedWindow = $null
if (-not [string]::IsNullOrWhiteSpace($WindowTitle)) {
    $matchedWindow = Find-MatchingWindow -query $WindowTitle -includeMin $false
    if ($null -eq $matchedWindow) {
        throw "No visible non-minimized window matched title substring: '$WindowTitle'. Run with -Mode info to list available windows."
    }
}

$capLeft = 0
$capTop = 0
$capWidth = 0
$capHeight = 0
$capTarget = ""

if ($null -ne $matchedWindow) {
    $capLeft = $matchedWindow.Left
    $capTop = $matchedWindow.Top
    $capWidth = $matchedWindow.Width
    $capHeight = $matchedWindow.Height
    $capTarget = "window:$($matchedWindow.Title)"
}
elseif ($AllMonitors) {
    $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $capLeft = $vs.Left
    $capTop = $vs.Top
    $capWidth = $vs.Width
    $capHeight = $vs.Height
    $capTarget = "all_monitors"
}
else {
    $screens = [System.Windows.Forms.Screen]::AllScreens
    if ($Monitor -ge 0 -and $Monitor -lt $screens.Length) {
        $scr = $screens[$Monitor]
        $capTarget = "monitor:$Monitor"
    }
    else {
        $scr = [System.Windows.Forms.Screen]::PrimaryScreen
        $capTarget = "primary_monitor"
    }
    $capLeft = $scr.Bounds.Left
    $capTop = $scr.Bounds.Top
    $capWidth = $scr.Bounds.Width
    $capHeight = $scr.Bounds.Height
}

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"

if ($Mode -eq "capture") {
    $imgPath = Join-Path $OutDir "capture_${timestamp}.png"
    Save-RegionCapture `
        -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight `
        -FilePath $imgPath -DrawGrid:$Grid.IsPresent -Step $GridStep `
        -DrawMarker:$MarkCursor.IsPresent -MarkerX $origPt.X -MarkerY $origPt.Y

    [PSCustomObject]@{
        mode   = "capture"
        target = $capTarget
        grid   = $Grid.IsPresent
        bounds = [PSCustomObject]@{ left = $capLeft; top = $capTop; width = $capWidth; height = $capHeight }
        cursor = [PSCustomObject]@{ x = $origPt.X; y = $origPt.Y }
        image  = $imgPath
    } | ConvertTo-Json -Depth 5
    exit 0
}

if ($Mode -eq "find-text") {
    if ([string]::IsNullOrWhiteSpace($Query)) {
        throw "Mode 'find-text' requires -Query."
    }
    $bmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
    try {
        $matches = @(Find-OcrMatchesInBitmap -Bitmap $bmp -CapLeft $capLeft -CapTop $capTop -SearchQuery $Query -ExactMatch:$Exact.IsPresent -LangTag $Language)
        $annotatedPath = $null
        if ($MarkMatches) {
            $annotatedPath = Join-Path $OutDir "find_text_${timestamp}.png"
            Save-BitmapWithOverlays -SourceBmp $bmp -Left $capLeft -Top $capTop -FilePath $annotatedPath `
                -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$false -MarkerX 0 -MarkerY 0 -MatchBoxes $matches
        }
        [PSCustomObject]@{
            mode           = "find-text"
            target         = $capTarget
            query          = $Query
            exact          = $Exact.IsPresent
            count          = $matches.Count
            matches        = @($matches)
            annotatedImage = $annotatedPath
        } | ConvertTo-Json -Depth 6
    }
    finally {
        $bmp.Dispose()
    }
    exit 0
}

if ($Mode -eq "wait") {
    if (($WaitFor -eq "text" -or $WaitFor -eq "text-gone") -and [string]::IsNullOrWhiteSpace($Query)) {
        throw "Mode 'wait' with -WaitFor '$WaitFor' requires -Query."
    }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $timeoutMs = [Math]::Max(500, $TimeoutSec * 1000)
    $poll = [Math]::Max(150, $PollMs)

    $baseBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
    $matched = $false
    $ocrMatches = @()
    $diffInfo = $null
    $lastBmp = $null

    try {
        while ($true) {
            if ($null -ne $lastBmp) { $lastBmp.Dispose(); $lastBmp = $null }
            $lastBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight

            if ($WaitFor -eq "change") {
                $d = [WebFly3rNativeV2]::ComputeDiff($baseBmp, $lastBmp, $DiffTolerance)
                if ($d.ChangedPercent -ge $ChangeThreshold) {
                    $matched = $true
                    $diffInfo = Build-DiffOutput -beforeBmp $baseBmp -afterBmp $lastBmp -capL $capLeft -capT $capTop -prefix "wait" -ts $timestamp
                    break
                }
            }
            else {
                $ocrMatches = Find-OcrMatchesInBitmap -Bitmap $lastBmp -CapLeft $capLeft -CapTop $capTop -SearchQuery $Query -ExactMatch:$Exact.IsPresent -LangTag $Language
                if ($WaitFor -eq "text" -and $ocrMatches.Count -gt 0) {
                    $matched = $true
                    break
                }
                if ($WaitFor -eq "text-gone" -and $ocrMatches.Count -eq 0) {
                    $matched = $true
                    break
                }
            }

            if ($sw.ElapsedMilliseconds -ge $timeoutMs) {
                break
            }
            Start-Sleep -Milliseconds $poll
        }

        $fullPath = $null
        if (-not $NoCapture -and $null -ne $lastBmp) {
            $fullPath = Join-Path $OutDir "wait_full_${timestamp}.png"
            Save-BitmapWithOverlays -SourceBmp $lastBmp -Left $capLeft -Top $capTop -FilePath $fullPath `
                -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$false -MarkerX 0 -MarkerY 0 -MatchBoxes $ocrMatches
        }

        [PSCustomObject]@{
            mode      = "wait"
            waitFor   = $WaitFor
            query     = $Query
            matched   = $matched
            elapsedMs = [int]$sw.ElapsedMilliseconds
            target    = $capTarget
            matches   = @($ocrMatches)
            diff      = $diffInfo
            fullImage = $fullPath
        } | ConvertTo-Json -Depth 6
    }
    finally {
        $baseBmp.Dispose()
        if ($null -ne $lastBmp) { $lastBmp.Dispose() }
    }
    exit 0
}

if ($Mode -eq "hover") {
    if ($X -eq [int]::MinValue -or $Y -eq [int]::MinValue) {
        throw "Mode 'hover' requires -X and -Y coordinates."
    }

    $beforeBmp = if ($Diff) { Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight } else { $null }
    try {
        $coords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
        Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $coords[0] -endY $coords[1] -moveSteps $Steps

        if ($DelayMs -gt 0) {
            Start-Sleep -Milliseconds $DelayMs
        }

        $curPt = New-Object WebFly3rNativeV2+POINT
        [void][WebFly3rNativeV2]::GetCursorPos([ref]$curPt)

        $afterBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
        try {
            $fullPath = Join-Path $OutDir "hover_full_${timestamp}.png"
            Save-BitmapWithOverlays -SourceBmp $afterBmp -Left $capLeft -Top $capTop -FilePath $fullPath `
                -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$MarkCursor.IsPresent -MarkerX $curPt.X -MarkerY $curPt.Y

            $diffInfo = if ($Diff) { Build-DiffOutput -beforeBmp $beforeBmp -afterBmp $afterBmp -capL $capLeft -capT $capTop -prefix "hover" -ts $timestamp } else { $null }
        }
        finally {
            $afterBmp.Dispose()
        }

        $crop = Save-CropAroundCursor -capL $capLeft -capT $capTop -capW $capWidth -capH $capHeight -cx $curPt.X -cy $curPt.Y -prefix "hover" -ts $timestamp

        if ($RestoreCursor) {
            [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
        }

        [PSCustomObject]@{
            mode       = "hover"
            target     = $capTarget
            hoveredAt  = [PSCustomObject]@{ x = $curPt.X; y = $curPt.Y }
            delayMs    = $DelayMs
            bounds     = [PSCustomObject]@{ left = $capLeft; top = $capTop; width = $capWidth; height = $capHeight }
            fullImage  = $fullPath
            cropImage  = $crop.path
            cropBounds = $crop.bounds
            diff       = $diffInfo
        } | ConvertTo-Json -Depth 5
    }
    finally {
        if ($null -ne $beforeBmp) { $beforeBmp.Dispose() }
    }
    exit 0
}

if ($Mode -eq "click") {
    if ($X -eq [int]::MinValue -or $Y -eq [int]::MinValue) {
        throw "Mode 'click' requires -X and -Y coordinates."
    }

    if ($FocusWindow -and $null -ne $matchedWindow -and -not $DryRun) {
        [void][WebFly3rNativeV2]::ForceForegroundWindow([IntPtr]::new($matchedWindow.Handle))
        Start-Sleep -Milliseconds 250
    }

    $beforeBmp = if ($Diff) { Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight } else { $null }
    try {
        $clickCount = if ($Triple) { 3 } elseif ($Double) { 2 } else { 1 }
        $coords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
        Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $coords[0] -endY $coords[1] -moveSteps $Steps

        if ($PreClickDelayMs -gt 0) {
            Start-Sleep -Milliseconds $PreClickDelayMs
        }

        $copiedText = $null
        if (-not $DryRun) {
            [WebFly3rNativeV2]::ClickMouse($Button, $clickCount)
            if ($SelectAll) {
                Start-Sleep -Milliseconds 100
                [WebFly3rNativeV2]::SendShortcut("ctrl+a")
            }
            if ($CopyAfter) {
                Start-Sleep -Milliseconds 100
                [WebFly3rNativeV2]::SendShortcut("ctrl+c")
                Start-Sleep -Milliseconds 150
                $copiedText = Get-ClipboardTextSafe
            }
        }

        if ($DelayMs -gt 0) {
            Start-Sleep -Milliseconds $DelayMs
        }

        $curPt = New-Object WebFly3rNativeV2+POINT
        [void][WebFly3rNativeV2]::GetCursorPos([ref]$curPt)

        $fullPath = $null
        $crop = @{ path = $null; bounds = $null }
        $diffInfo = $null
        if (-not $NoCapture -or $Diff) {
            $afterBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
            try {
                if (-not $NoCapture) {
                    $fullPath = Join-Path $OutDir "click_full_${timestamp}.png"
                    Save-BitmapWithOverlays -SourceBmp $afterBmp -Left $capLeft -Top $capTop -FilePath $fullPath `
                        -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$MarkCursor.IsPresent -MarkerX $curPt.X -MarkerY $curPt.Y
                }
                if ($Diff) {
                    $diffInfo = Build-DiffOutput -beforeBmp $beforeBmp -afterBmp $afterBmp -capL $capLeft -capT $capTop -prefix "click" -ts $timestamp
                }
            }
            finally {
                $afterBmp.Dispose()
            }
            if (-not $NoCapture) {
                $crop = Save-CropAroundCursor -capL $capLeft -capT $capTop -capW $capWidth -capH $capHeight -cx $curPt.X -cy $curPt.Y -prefix "click" -ts $timestamp
            }
        }

        if ($RestoreCursor) {
            [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
        }

        [PSCustomObject]@{
            mode          = "click"
            dryRun        = $DryRun.IsPresent
            button        = $Button
            clicks        = $clickCount
            double        = $Double.IsPresent
            triple        = $Triple.IsPresent
            selectAll     = $SelectAll.IsPresent
            copyAfter     = $CopyAfter.IsPresent
            clipboardText = $copiedText
            target        = $capTarget
            clickedAt     = [PSCustomObject]@{ x = $curPt.X; y = $curPt.Y }
            delayMs       = $DelayMs
            bounds        = [PSCustomObject]@{ left = $capLeft; top = $capTop; width = $capWidth; height = $capHeight }
            fullImage     = $fullPath
            cropImage     = $crop.path
            cropBounds    = $crop.bounds
            diff          = $diffInfo
        } | ConvertTo-Json -Depth 5
    }
    finally {
        if ($null -ne $beforeBmp) { $beforeBmp.Dispose() }
    }
    exit 0
}

if ($Mode -eq "drag") {
    if ($X -eq [int]::MinValue -or $Y -eq [int]::MinValue -or $EndX -eq [int]::MinValue -or $EndY -eq [int]::MinValue) {
        throw "Mode 'drag' requires -X, -Y, -EndX, and -EndY coordinates."
    }

    $startCoords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
    $endCoords = Resolve-TargetCoords -inX $EndX -inY $EndY -origPoint $origPt -win $matchedWindow
    $dragSteps = if ($Steps -lt 12) { 14 } else { $Steps }

    Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $startCoords[0] -endY $startCoords[1] -moveSteps 6
    if ($PreClickDelayMs -gt 0) {
        Start-Sleep -Milliseconds $PreClickDelayMs
    }

    $copiedText = $null
    if (-not $DryRun) {
        [WebFly3rNativeV2]::MouseDown($Button)
        Start-Sleep -Milliseconds 45
        Move-CursorSmooth -startX $startCoords[0] -startY $startCoords[1] -endX $endCoords[0] -endY $endCoords[1] -moveSteps $dragSteps
        Start-Sleep -Milliseconds 45
        [WebFly3rNativeV2]::MouseUp($Button)

        if ($CopyAfter) {
            Start-Sleep -Milliseconds 100
            [WebFly3rNativeV2]::SendShortcut("ctrl+c")
            Start-Sleep -Milliseconds 150
            $copiedText = Get-ClipboardTextSafe
        }
    }

    if ($DelayMs -gt 0) {
        Start-Sleep -Milliseconds $DelayMs
    }

    $curPt = New-Object WebFly3rNativeV2+POINT
    [void][WebFly3rNativeV2]::GetCursorPos([ref]$curPt)

    $fullPath = $null
    if (-not $NoCapture) {
        $fullPath = Join-Path $OutDir "drag_full_${timestamp}.png"
        Save-RegionCapture `
            -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight `
            -FilePath $fullPath -DrawGrid:$Grid.IsPresent -Step $GridStep `
            -DrawMarker:$MarkCursor.IsPresent -MarkerX $curPt.X -MarkerY $curPt.Y
    }

    if ($RestoreCursor) {
        [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
    }

    [PSCustomObject]@{
        mode          = "drag"
        dryRun        = $DryRun.IsPresent
        button        = $Button
        copyAfter     = $CopyAfter.IsPresent
        clipboardText = $copiedText
        target        = $capTarget
        from          = [PSCustomObject]@{ x = $startCoords[0]; y = $startCoords[1] }
        to            = [PSCustomObject]@{ x = $endCoords[0]; y = $endCoords[1] }
        delayMs       = $DelayMs
        fullImage     = $fullPath
    } | ConvertTo-Json -Depth 5
    exit 0
}

if ($Mode -eq "keys") {
    if ([string]::IsNullOrWhiteSpace($Shortcut) -and [string]::IsNullOrEmpty($Text) -and [string]::IsNullOrEmpty($PasteText) -and -not $ReadClipboard) {
        throw "Mode 'keys' requires -Shortcut, -Text, -PasteText, and/or -ReadClipboard."
    }

    $beforeBmp = if ($Diff) { Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight } else { $null }
    try {
        $curPt = $origPt
        if ($X -ne [int]::MinValue -and $Y -ne [int]::MinValue) {
            $coords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
            Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $coords[0] -endY $coords[1] -moveSteps $Steps
            if ($PreClickDelayMs -gt 0) { Start-Sleep -Milliseconds $PreClickDelayMs }
            if (-not $DryRun) {
                [WebFly3rNativeV2]::ClickMouse("left", 1)
                Start-Sleep -Milliseconds 100
            }
            [void][WebFly3rNativeV2]::GetCursorPos([ref]$curPt)
        }

        if (-not $DryRun) {
            if ($SelectAll) {
                [WebFly3rNativeV2]::SendShortcut("ctrl+a")
                Start-Sleep -Milliseconds 80
            }
            if (-not [string]::IsNullOrWhiteSpace($Shortcut)) {
                [WebFly3rNativeV2]::SendShortcut($Shortcut)
                Start-Sleep -Milliseconds 120
            }
            if (-not [string]::IsNullOrEmpty($PasteText)) {
                $priorClip = $null
                if ($RestoreClipboard) { $priorClip = Get-ClipboardTextSafe }
                [System.Windows.Forms.Clipboard]::SetText($PasteText)
                Start-Sleep -Milliseconds 60
                [WebFly3rNativeV2]::SendShortcut("ctrl+v")
                Start-Sleep -Milliseconds 120
                if ($RestoreClipboard -and $null -ne $priorClip) {
                    if ($priorClip.Length -gt 0) { [System.Windows.Forms.Clipboard]::SetText($priorClip) }
                }
            }
            if (-not [string]::IsNullOrEmpty($Text)) {
                [WebFly3rNativeV2]::TypeText($Text)
                Start-Sleep -Milliseconds 100
            }
        }

        if ($DelayMs -gt 0 -and (-not [string]::IsNullOrWhiteSpace($Shortcut) -or -not [string]::IsNullOrEmpty($Text) -or -not [string]::IsNullOrEmpty($PasteText))) {
            Start-Sleep -Milliseconds $DelayMs
        }

        $clipText = $null
        if ($ReadClipboard -or ($CopyAfter -and -not $DryRun)) {
            if ($CopyAfter -and -not $DryRun -and ($Shortcut.ToLowerInvariant() -ne "ctrl+c")) {
                [WebFly3rNativeV2]::SendShortcut("ctrl+c")
                Start-Sleep -Milliseconds 150
            }
            $clipText = Get-ClipboardTextSafe
        }

        $fullPath = $null
        $diffInfo = $null
        if (-not $NoCapture -or $Diff) {
            $afterBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
            try {
                if (-not $NoCapture) {
                    $fullPath = Join-Path $OutDir "keys_full_${timestamp}.png"
                    Save-BitmapWithOverlays -SourceBmp $afterBmp -Left $capLeft -Top $capTop -FilePath $fullPath `
                        -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$MarkCursor.IsPresent -MarkerX $curPt.X -MarkerY $curPt.Y
                }
                if ($Diff) {
                    $diffInfo = Build-DiffOutput -beforeBmp $beforeBmp -afterBmp $afterBmp -capL $capLeft -capT $capTop -prefix "keys" -ts $timestamp
                }
            }
            finally {
                $afterBmp.Dispose()
            }
        }

        if ($RestoreCursor) {
            [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
        }

        [PSCustomObject]@{
            mode          = "keys"
            dryRun        = $DryRun.IsPresent
            shortcut      = $Shortcut
            pastedLength  = if ([string]::IsNullOrEmpty($PasteText)) { 0 } else { $PasteText.Length }
            typedLength   = if ([string]::IsNullOrEmpty($Text)) { 0 } else { $Text.Length }
            clipboardText = $clipText
            target        = $capTarget
            fullImage     = $fullPath
            diff          = $diffInfo
        } | ConvertTo-Json -Depth 5
    }
    finally {
        if ($null -ne $beforeBmp) { $beforeBmp.Dispose() }
    }
    exit 0
}

if ($Mode -eq "scroll") {
    if ($Delta -eq 0) {
        throw "Mode 'scroll' requires a non-zero -Delta (e.g., -Delta -360 to scroll down, -Delta 360 to scroll up)."
    }

    $beforeBmp = if ($Diff) { Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight } else { $null }
    try {
        $curPt = $origPt
        if ($X -ne [int]::MinValue -and $Y -ne [int]::MinValue) {
            $coords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
            Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $coords[0] -endY $coords[1] -moveSteps $Steps
            if ($PreClickDelayMs -gt 0) { Start-Sleep -Milliseconds $PreClickDelayMs }
            [void][WebFly3rNativeV2]::GetCursorPos([ref]$curPt)
        }

        if (-not $DryRun) {
            [WebFly3rNativeV2]::ScrollWheel($Delta)
        }

        if ($DelayMs -gt 0) {
            Start-Sleep -Milliseconds $DelayMs
        }

        $fullPath = $null
        $diffInfo = $null
        if (-not $NoCapture -or $Diff) {
            $afterBmp = Capture-Bitmap -Left $capLeft -Top $capTop -Width $capWidth -Height $capHeight
            try {
                if (-not $NoCapture) {
                    $fullPath = Join-Path $OutDir "scroll_full_${timestamp}.png"
                    Save-BitmapWithOverlays -SourceBmp $afterBmp -Left $capLeft -Top $capTop -FilePath $fullPath `
                        -DrawGrid:$Grid.IsPresent -Step $GridStep -DrawMarker:$MarkCursor.IsPresent -MarkerX $curPt.X -MarkerY $curPt.Y
                }
                if ($Diff) {
                    $diffInfo = Build-DiffOutput -beforeBmp $beforeBmp -afterBmp $afterBmp -capL $capLeft -capT $capTop -prefix "scroll" -ts $timestamp
                }
            }
            finally {
                $afterBmp.Dispose()
            }
        }

        if ($RestoreCursor) {
            [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
        }

        [PSCustomObject]@{
            mode       = "scroll"
            dryRun     = $DryRun.IsPresent
            delta      = $Delta
            target     = $capTarget
            scrolledAt = [PSCustomObject]@{ x = $curPt.X; y = $curPt.Y }
            delayMs    = $DelayMs
            bounds     = [PSCustomObject]@{ left = $capLeft; top = $capTop; width = $capWidth; height = $capHeight }
            fullImage  = $fullPath
            diff       = $diffInfo
        } | ConvertTo-Json -Depth 5
    }
    finally {
        if ($null -ne $beforeBmp) { $beforeBmp.Dispose() }
    }
    exit 0
}

if ($Mode -eq "get-path") {
    $explorerPaths = @()
    $matchedExplorer = @()

    if ($PathMethod -eq "auto" -or $PathMethod -eq "explorer") {
        $explorerPaths = Get-OpenExplorerPaths
        if (-not [string]::IsNullOrWhiteSpace($WindowTitle)) {
            $matchedExplorer = @($explorerPaths | Where-Object {
                ($_.title -and $_.title.IndexOf($WindowTitle, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) -or
                ($_.path -and $_.path.IndexOf($WindowTitle, [System.StringComparison]::OrdinalIgnoreCase) -ge 0)
            })
        }
        else {
            $matchedExplorer = $explorerPaths
        }
    }

    if ($PathMethod -eq "explorer" -or ($PathMethod -eq "auto" -and -not [string]::IsNullOrWhiteSpace($WindowTitle) -and $matchedExplorer.Count -gt 0)) {
        [PSCustomObject]@{
            mode            = "get-path"
            method          = "explorer"
            dryRun          = $DryRun.IsPresent
            explorerWindows = @($matchedExplorer)
            detectedPaths   = @($matchedExplorer | ForEach-Object { $_.path })
            clipboardText   = $null
            addressBarImage = $null
        } | ConvertTo-Json -Depth 5
        exit 0
    }

    $usedMethod = if ($PathMethod -eq "auto") { "ctrl-l" } else { $PathMethod }
    $clipText = $null
    $detected = @()

    if ($usedMethod -eq "ctrl-l" -and -not $DryRun) {
        if ($X -ne [int]::MinValue -and $Y -ne [int]::MinValue) {
            $coords = Resolve-TargetCoords -inX $X -inY $Y -origPoint $origPt -win $matchedWindow
            Move-CursorSmooth -startX $origPt.X -startY $origPt.Y -endX $coords[0] -endY $coords[1] -moveSteps $Steps
            if ($PreClickDelayMs -gt 0) { Start-Sleep -Milliseconds $PreClickDelayMs }
            [WebFly3rNativeV2]::ClickMouse("left", 1)
            Start-Sleep -Milliseconds 120
        }
        elseif ($null -ne $matchedWindow) {
            $hWnd = [IntPtr]::new($matchedWindow.Handle)
            [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
            Start-Sleep -Milliseconds 220
        }

        [WebFly3rNativeV2]::SendShortcut("ctrl+l")
        Start-Sleep -Milliseconds 140
        [WebFly3rNativeV2]::SendShortcut("ctrl+c")
        Start-Sleep -Milliseconds 180
        $clipText = Get-ClipboardTextSafe
        $detected = Extract-DetectedPaths -text $clipText
    }
    elseif ($null -ne $matchedWindow -and -not $DryRun) {
        $hWnd = [IntPtr]::new($matchedWindow.Handle)
        [void][WebFly3rNativeV2]::ForceForegroundWindow($hWnd)
        Start-Sleep -Milliseconds 220
    }

    $barPath = $null
    $barBounds = $null
    if (-not $NoCapture -and $capWidth -gt 0 -and $capHeight -gt 0) {
        $barH = [Math]::Min(220, $capHeight)
        $barPath = Join-Path $OutDir "address_bar_${timestamp}.png"
        Save-RegionCapture `
            -Left $capLeft -Top $capTop -Width $capWidth -Height $barH `
            -FilePath $barPath -DrawGrid:$Grid.IsPresent -Step $GridStep `
            -DrawMarker:$false -MarkerX 0 -MarkerY 0
        $barBounds = [PSCustomObject]@{ left = $capLeft; top = $capTop; width = $capWidth; height = $barH }
    }

    if ($RestoreCursor) {
        [void][WebFly3rNativeV2]::SetCursorPos($origPt.X, $origPt.Y)
    }

    [PSCustomObject]@{
        mode             = "get-path"
        method           = $usedMethod
        dryRun           = $DryRun.IsPresent
        target           = $capTarget
        explorerWindows  = @($explorerPaths)
        clipboardText    = $clipText
        detectedPaths    = @($detected)
        addressBarImage  = $barPath
        addressBarBounds = $barBounds
    } | ConvertTo-Json -Depth 5
    exit 0
}
