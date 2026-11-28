@echo off
setlocal EnableExtensions

:: ============================================================================
:: Quick Screen Rotation (.bat)
:: Cycles screen orientation: 0 -> 90 -> 180 -> 270 -> 0 on the active display
:: ============================================================================
::
:: CONFIGURATION (edit anytime - changes apply immediately, even when pinned!)
::
:: ROTATION_MODE options:
::   cycle      - Cycle clockwise:         0 -> 90 -> 180 -> 270 -> 0 (Default)
::   ccw        - Cycle counter-clockwise: 0 -> 270 -> 180 -> 90 -> 0
::   toggle90   - Toggle Landscape (0) <-> Portrait (90)
::   toggle270  - Toggle Landscape (0) <-> Portrait Flipped (270)
::   toggle180  - Toggle Landscape (0) <-> Upside-Down (180)
::   0|90|180|270 - Set a specific orientation angle directly
::
:: TARGET_DISPLAY options:
::   cursor     - Rotate the display where the mouse cursor is (Default)
::   primary    - Always rotate the primary display
::   1, 2, ...  - Always rotate a specific display number (e.g. 2)
:: ============================================================================

set "ROTATION_MODE=cycle"
set "TARGET_DISPLAY=cursor"

set "SCRIPT_DIR=%~dp0"
set "HELPER_EXE=%SCRIPT_DIR%ScreenRotate.exe"

:: Handle special flags
if /i "%~1"=="--rebuild" goto :build_helper
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="/?" goto :show_help

:: Auto-build native helper on first run (or if copied alone to another PC)
if not exist "%HELPER_EXE%" call :build_helper_sub
if not exist "%HELPER_EXE%" exit /b 1

:: Status / dry-run check (does not modify screen orientation)
if /i not "%~1"=="--status" goto :run_main
if not "%~2"=="" set "ROTATION_MODE=%~2"
if not "%~3"=="" set "TARGET_DISPLAY=%~3"
"%HELPER_EXE%" --status "%ROTATION_MODE%" "%TARGET_DISPLAY%"
exit /b %ERRORLEVEL%

:run_main
:: When clicked from the taskbar launcher, %~2 holds the display under the cursor at click time
if /i "%~1"=="--from-launcher" goto :from_launcher
if not "%~1"=="" set "ROTATION_MODE=%~1"
if not "%~2"=="" set "TARGET_DISPLAY=%~2"
goto :exec_now

:from_launcher
if /i "%TARGET_DISPLAY%"=="cursor" if not "%~2"=="" set "TARGET_DISPLAY=%~2"

:exec_now
"%HELPER_EXE%" --exec "%ROTATION_MODE%" "%TARGET_DISPLAY%"
exit /b %ERRORLEVEL%

:show_help
echo Usage:
echo   RotateScreen.bat [mode] [display]
echo.
echo Modes:
echo   cycle       Cycle 0 -^> 90 -^> 180 -^> 270 -^> 0 (default)
echo   ccw         Cycle 0 -^> 270 -^> 180 -^> 90 -^> 0
echo   toggle90    Toggle 0 ^<-^> 90
echo   toggle270   Toggle 0 ^<-^> 270
echo   toggle180   Toggle 0 ^<-^> 180
echo   0^|90^|180^|270  Set exact orientation angle
echo.
echo Displays:
echo   cursor      Active display under mouse cursor (default)
echo   primary     Primary display
echo   1, 2, ...   Specific display number
echo.
echo Maintenance:
echo   RotateScreen.bat --status    Show detected display and next rotation
echo   RotateScreen.bat --rebuild   Rebuild ScreenRotate.exe and shortcut
exit /b 0

:build_helper
call :build_helper_sub
exit /b %ERRORLEVEL%

:build_helper_sub
set "ROTATE_BAT_FILE=%~f0"
set "ROTATE_BAT_DIR=%SCRIPT_DIR%"
echo Building native screen rotation helper and taskbar shortcut...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
  "$bat = $env:ROTATE_BAT_FILE; $dir = $env:ROTATE_BAT_DIR;" ^
  "$lines = [System.IO.File]::ReadAllLines($bat);" ^
  "$icoBegin = [Array]::IndexOf($lines, ':: === ICON_BASE64_BEGIN ===');" ^
  "$icoEnd   = [Array]::IndexOf($lines, ':: === ICON_BASE64_END ===');" ^
  "$csIdx    = [Array]::IndexOf($lines, ':: === CSHARP_SOURCE_BEGIN ===');" ^
  "if ($csIdx -lt 0) { Write-Error 'Embedded C# source marker not found.'; exit 1 }" ^
  "$icoPath = Join-Path $dir 'rotate-arrow.ico';" ^
  "if ((-not (Test-Path $icoPath)) -and ($icoBegin -ge 0) -and ($icoEnd -gt $icoBegin)) {" ^
  "  $b64 = ($lines[($icoBegin + 1)..($icoEnd - 1)] | ForEach-Object { $_.Substring(3).Trim() }) -join '';" ^
  "  [System.IO.File]::WriteAllBytes($icoPath, [Convert]::FromBase64String($b64));" ^
  "}" ^
  "$cs = ($lines[($csIdx + 1)..($lines.Length - 1)]) -join [Environment]::NewLine;" ^
  "$csPath = Join-Path $env:TEMP ('RotateScreen_' + [Guid]::NewGuid().ToString('N') + '.cs');" ^
  "[System.IO.File]::WriteAllText($csPath, $cs, [System.Text.Encoding]::UTF8);" ^
  "$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe';" ^
  "if (-not (Test-Path $csc)) { $csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }" ^
  "$exePath = Join-Path $dir 'ScreenRotate.exe';" ^
  "if (Test-Path $icoPath) {" ^
  "  & $csc /nologo /optimize+ /platform:anycpu /target:winexe /win32icon:$icoPath /out:$exePath $csPath;" ^
  "} else {" ^
  "  & $csc /nologo /optimize+ /platform:anycpu /target:winexe /out:$exePath $csPath;" ^
  "}" ^
  "$compileCode = $LASTEXITCODE;" ^
  "Remove-Item $csPath -Force -ErrorAction SilentlyContinue;" ^
  "if ($compileCode -ne 0) { exit $compileCode }" ^
  "$lnkPath = Join-Path $dir 'Rotate Screen.lnk';" ^
  "$wsh = New-Object -ComObject WScript.Shell;" ^
  "$sc = $wsh.CreateShortcut($lnkPath);" ^
  "$sc.TargetPath = $exePath;" ^
  "$sc.WorkingDirectory = $dir.TrimEnd('\');" ^
  "if (Test-Path $icoPath) { $sc.IconLocation = \"$icoPath,0\" } else { $sc.IconLocation = \"$exePath,0\" }" ^
  "$sc.Description = 'Rotate active screen (0 -> 90 -> 180 -> 270)';" ^
  "$sc.Save();" ^
  "& $exePath --refresh-icons;"
exit /b %ERRORLEVEL%

:: === ICON_BASE64_BEGIN ===
:: AAABAAEAICAAAAEAIACoEAAAFgAAACgAAAAgAAAAQAAAAAEAIAAAAAAAABAAAMMOAADDDgAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAP///wD///8B////D////yz///9H////Vv///1f///9I////Lf///xD/
:: //8B////AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP//
:: /wD///8R////Ef///wD///8AAAAAAP///wD///8F////Nv///4j////I////6v////j////9////
:: /f////n////r////yf///4n///84////Bv///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAD///8A////Jf///7////+/////Jf///wD///8A////KP///5n////s////////////
:: //////////////7////+/////////////////////////+3///+a////Kf///wD///8AAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAP///wD///9X/////f////3///9X////AP///1L////Y////
:: ///////////6////1f///5////90////Xv///17///9z////nf///9T////5///////////////Y
:: ////U////wL///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///1v////+/////v///13/
:: //9f////7P/////////9////yf///2D///8Z////Av///wAAAAAAAAAAAP///wD///8C////GP//
:: /1z////F/////f/////////t////ZP///wL///8AAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////
:: W/////7////8////q////+j/////////9v///47///8Y////AP///wAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAD///8A////AP///xb///+J////9P/////////s////U////wD///8AAAAAAAAAAAAA
:: AAAAAAAAAP///wD///9b/////v/////////8//////////b///94////B////wAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///wb///9y////9f/////////X////
:: Kf///wAAAAAAAAAAAAAAAAAAAAAA////AP///1v////+///////////////+////i////wb///8A
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///wb/
:: //+J/////v////////+Z////BP///wAAAAAAAAAAAAAAAAD///8A////W/////7/////////////
:: /+z///90////Wf///1v///9Y////Jv///wD///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAA////AP///xj////F/////////+v///83////AAAAAAAAAAAAAAAAAP///wD///9a
:: /////v///////////////v////3////+/////v////////+/////EP///wAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////AP///17////6/////////4f///8A////AAAA
:: AAAAAAAA////AP///zz////q//////////7////+/////v////7////+/////////7////8Q////
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////Gv///9T/////
:: ////x////w////8AAAAAAAAAAAD///8A////BP///z3///9b////W////1v///9b////W////1v/
:: //9Y////Jv///wD///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP//
:: /wD///8B////n//////////q////LP///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAA////AP///wD///9z//////////b///9C////AAAAAAAAAAAA////AP///wD/
:: //8P////Ev///wH///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///y/////H////tv///x3///8AAAAA
:: AAAAAAD///8A////Hf///7b////H////MP///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////Af///xL/
:: //8P////AP///wAAAAAAAAAAAP///wD///9C////9v////////90////AP///wAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///y3////q/////////6D///8B
:: ////AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////AP///yb/
:: //9Y////W////1v///9b////W////1v///9b////PP///wT///8AAAAAAAAAAAD///8A////EP//
:: /8j/////////1f///xr///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AP///wD///8Q////v//////////+/////v////7////+/////v/////////p////PP///wAAAAAA
:: AAAAAP///wD///8A////iP/////////7////X////wD///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAA////AP///xD///+///////////7////+/////f////7/////////////
:: //7///9a////AAAAAAAAAAAAAAAAAP///wD///84////6//////////G////GP///wAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////AP///yb///9Y////W////1n///90
:: ////7P///////////////v///1v///8AAAAAAAAAAAAAAAAA////AP///wT///+Z//////////7/
:: //+L////Bv///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAD///8A////Bv///4v////+///////////////+////W////wAAAAAAAAAAAAAAAAAAAAAA////
:: AP///yn////X//////////X///90////Bv///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAA////AP///wf///94////9v/////////8//////////7///9b////AAAAAAAA
:: AAAAAAAAAAAAAAD///8A////AP///1P////s//////////X///+K////F////wD///8AAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAA////AP///wD///8Y////jv////b/////////6P///6v////8////
:: /v///1v///8AAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////Av///2T////t//////////3////G
:: ////Xv///xj///8C////AAAAAAAAAAAA////AP///wL///8a////YP///8n////9/////////+3/
:: //9f////Xf////7////+////W////wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8A////Av//
:: /1P////Z///////////////6////1P///57///90////X////1////91////n////9b////6////
:: ///////////Y////U////wD///9X/////f////3///9X////AAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAD///8A////AP///yr///+b////7f//////////////////////////////////////
:: ///////////////////s////mf///yn///8A////AP///yb///+/////v////yX///8AAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////AP///wb///84////if///8n////r////
:: +f////3////9////+P///+r////I////iP///zb///8F////AAAAAAD///8A////AP///xH///8R
:: ////AP///wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP///wD/
:: //8B////EP///y3///9I////V////1f///9H////LP///w////8B////AAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
:: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////
:: ////////4Af/w4AB/8MAAP/CAAA/wAPAH8Af+B/AP/wPwH/+B8AP/wfAB/+HwAf/g8AP/4P////D
:: 4///w8P//8fD////wf/wA8H/4APh/+AD4P/wA+B//gPwP/wD+B/4A/gDwAP8AABD/wAAw/+AAcP/
:: 4Af///////////8=
:: === ICON_BASE64_END ===

:: === CSHARP_SOURCE_BEGIN ===
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;

internal static class RotateScreenApp
{
    private const int ENUM_CURRENT_SETTINGS = -1;
    private const int DM_DISPLAYORIENTATION = 0x00000080;
    private const int DM_PELSWIDTH          = 0x00080000;
    private const int DM_PELSHEIGHT         = 0x00100000;
    private const uint CDS_UPDATEREGISTRY   = 0x00000001;
    private const int DISP_CHANGE_SUCCESSFUL = 0;
    private const int DISP_CHANGE_BADMODE    = -2;
    private const uint MONITOR_DEFAULTTONEAREST = 2;
    private const int DISPLAY_DEVICE_PRIMARY_DEVICE = 0x00000004;
    private const int ATTACH_PARENT_PROCESS = -1;
    private const int SHCNE_ASSOCCHANGED = 0x08000000;
    private const uint SHCNF_IDLIST = 0x0000;

    [StructLayout(LayoutKind.Sequential)]
    private struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    private struct MONITORINFOEX
    {
        public int cbSize;
        public int rcMonitorLeft, rcMonitorTop, rcMonitorRight, rcMonitorBottom;
        public int rcWorkLeft, rcWorkTop, rcWorkRight, rcWorkBottom;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szDevice;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    private struct DISPLAY_DEVICE
    {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string DeviceKey;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    private struct DEVMODE
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string dmDeviceName;
        public short dmSpecVersion;
        public short dmDriverVersion;
        public short dmSize;
        public short dmDriverExtra;
        public int dmFields;
        public int dmPositionX;
        public int dmPositionY;
        public int dmDisplayOrientation;
        public int dmDisplayFixedOutput;
        public short dmColor;
        public short dmDuplex;
        public short dmYResolution;
        public short dmTTOption;
        public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string dmFormName;
        public short dmLogPixels;
        public int dmBitsPerPel;
        public int dmPelsWidth;
        public int dmPelsHeight;
        public int dmDisplayFlags;
        public int dmDisplayFrequency;
        public int dmICMMethod;
        public int dmICMIntent;
        public int dmMediaType;
        public int dmDitherType;
        public int dmReserved1;
        public int dmReserved2;
        public int dmPanningWidth;
        public int dmPanningHeight;
    }

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    [DllImport("user32.dll")]
    private static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX lpmi);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    private static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    private static extern int EnumDisplaySettingsEx(string lpszDeviceName, int iModeNum, ref DEVMODE lpDevMode, int dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    private static extern int ChangeDisplaySettingsEx(string lpszDeviceName, ref DEVMODE lpDevMode, IntPtr hwnd, uint dwflags, IntPtr lParam);

    [DllImport("kernel32.dll")]
    private static extern bool AttachConsole(int dwProcessId);

    [DllImport("shell32.dll")]
    private static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);

    [STAThread]
    private static int Main(string[] args)
    {
        EnablePerMonitorDpiAwareness();

        if (args.Length >= 1 && string.Equals(args[0], "--refresh-icons", StringComparison.OrdinalIgnoreCase))
        {
            SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, IntPtr.Zero, IntPtr.Zero);
            return 0;
        }

        // Launched with no args (e.g., clicked directly from Taskbar or Shortcut):
        // Capture the display under the cursor immediately, then invoke RotateScreen.bat silently
        // so any user edits to RotateScreen.bat are always honored.
        if (args.Length == 0)
        {
            string clickedDisplay = GetDisplayFromCursor();
            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string batPath = Path.Combine(baseDir, "RotateScreen.bat");

            if (File.Exists(batPath))
            {
                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = Path.Combine(Environment.SystemDirectory, "cmd.exe"),
                    Arguments = "/d /c \"\"" + batPath + "\" --from-launcher \"" + clickedDisplay + "\"\"",
                    WorkingDirectory = baseDir,
                    CreateNoWindow = true,
                    UseShellExecute = false,
                    WindowStyle = ProcessWindowStyle.Hidden
                };
                Process.Start(psi);
                return 0;
            }

            return ExecuteRotation("cycle", clickedDisplay, false);
        }

        string action = args[0];
        string mode = args.Length >= 2 ? args[1] : "cycle";
        string target = args.Length >= 3 ? args[2] : "cursor";

        if (string.Equals(action, "--status", StringComparison.OrdinalIgnoreCase))
        {
            return ExecuteRotation(mode, target, true);
        }

        if (string.Equals(action, "--exec", StringComparison.OrdinalIgnoreCase))
        {
            return ExecuteRotation(mode, target, false);
        }

        return ExecuteRotation(action, mode, false);
    }

    private static void EnablePerMonitorDpiAwareness()
    {
        try
        {
            // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
            SetProcessDpiAwarenessContext(new IntPtr(-4));
        }
        catch
        {
            try { SetProcessDPIAware(); } catch { }
        }
    }

    private static string ResolveTargetDevice(string target)
    {
        if (string.IsNullOrWhiteSpace(target) || string.Equals(target, "cursor", StringComparison.OrdinalIgnoreCase))
        {
            return GetDisplayFromCursor();
        }

        if (string.Equals(target, "primary", StringComparison.OrdinalIgnoreCase))
        {
            return GetPrimaryDisplay();
        }

        if (target.StartsWith("\\\\.\\DISPLAY", StringComparison.OrdinalIgnoreCase))
        {
            return target.ToUpperInvariant();
        }

        int displayNum;
        if (int.TryParse(target.Trim(), out displayNum) && displayNum >= 1)
        {
            return "\\\\.\\DISPLAY" + displayNum;
        }

        return GetDisplayFromCursor();
    }

    private static string GetDisplayFromCursor()
    {
        POINT pt;
        if (GetCursorPos(out pt))
        {
            IntPtr hMon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
            if (hMon != IntPtr.Zero)
            {
                MONITORINFOEX mi = new MONITORINFOEX();
                mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
                if (GetMonitorInfo(hMon, ref mi) && !string.IsNullOrEmpty(mi.szDevice))
                {
                    return mi.szDevice;
                }
            }
        }
        return GetPrimaryDisplay();
    }

    private static string GetPrimaryDisplay()
    {
        for (uint i = 0; i < 16; i++)
        {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0))
                break;

            if ((dd.StateFlags & DISPLAY_DEVICE_PRIMARY_DEVICE) != 0 && !string.IsNullOrEmpty(dd.DeviceName))
                return dd.DeviceName;
        }
        return "\\\\.\\DISPLAY1";
    }

    private static int ComputeNextOrientation(string mode, int current)
    {
        string m = (mode ?? "cycle").Trim().ToLowerInvariant();
        switch (m)
        {
            case "0":
            case "landscape":
                return 0;
            case "90":
            case "portrait":
                return 1;
            case "180":
            case "flipped":
                return 2;
            case "270":
            case "portrait270":
                return 3;
            case "toggle90":
                return current == 0 ? 1 : 0;
            case "toggle270":
                return current == 0 ? 3 : 0;
            case "toggle180":
                return current == 0 ? 2 : 0;
            case "ccw":
            case "reverse":
                return (current + 3) % 4;
            case "cycle":
            default:
                return (current + 1) % 4;
        }
    }

    private static string FormatOrientation(int orientation)
    {
        switch (orientation)
        {
            case 0: return "0 deg (Landscape)";
            case 1: return "90 deg (Portrait)";
            case 2: return "180 deg (Landscape Flipped)";
            case 3: return "270 deg (Portrait Flipped)";
            default: return orientation.ToString();
        }
    }

    private static int ExecuteRotation(string mode, string target, bool dryRun)
    {
        string device = ResolveTargetDevice(target);
        DEVMODE currentDm = new DEVMODE();
        currentDm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));

        if (EnumDisplaySettingsEx(device, ENUM_CURRENT_SETTINGS, ref currentDm, 0) == 0)
        {
            if (dryRun)
            {
                AttachConsoleIfNeeded();
                Console.Error.WriteLine("Failed to query display settings for " + device);
            }
            return 2;
        }

        int currentOrientation = currentDm.dmDisplayOrientation;
        int nextOrientation = ComputeNextOrientation(mode, currentOrientation);

        if (dryRun)
        {
            int nextW = (((currentOrientation ^ nextOrientation) & 1) != 0) ? currentDm.dmPelsHeight : currentDm.dmPelsWidth;
            int nextH = (((currentOrientation ^ nextOrientation) & 1) != 0) ? currentDm.dmPelsWidth : currentDm.dmPelsHeight;
            AttachConsoleIfNeeded();
            Console.WriteLine("Target Display      : " + device + " (from '" + target + "')");
            Console.WriteLine("Current Resolution  : " + currentDm.dmPelsWidth + "x" + currentDm.dmPelsHeight + " @ " + currentDm.dmDisplayFrequency + "Hz");
            Console.WriteLine("Current Orientation : " + FormatOrientation(currentOrientation));
            Console.WriteLine("Next Orientation    : " + FormatOrientation(nextOrientation) + " (" + nextW + "x" + nextH + ")");
            Console.WriteLine("DEVMODE Struct Size : " + currentDm.dmSize + " bytes");
            return 0;
        }

        if (nextOrientation == currentOrientation)
            return 0;

        bool isCycle = string.IsNullOrWhiteSpace(mode)
            || string.Equals(mode, "cycle", StringComparison.OrdinalIgnoreCase)
            || string.Equals(mode, "ccw", StringComparison.OrdinalIgnoreCase)
            || string.Equals(mode, "reverse", StringComparison.OrdinalIgnoreCase);
        int cycleStep = (string.Equals(mode, "ccw", StringComparison.OrdinalIgnoreCase)
            || string.Equals(mode, "reverse", StringComparison.OrdinalIgnoreCase)) ? 3 : 1;

        int candidate = nextOrientation;
        for (int attempt = 0; attempt < 3; attempt++)
        {
            int rc = TryApplyOrientation(device, candidate);
            if (rc == DISP_CHANGE_SUCCESSFUL)
                return 0;

            if (!isCycle || rc != DISP_CHANGE_BADMODE)
                return rc;

            candidate = (candidate + cycleStep) % 4;
            if (candidate == currentOrientation)
                break;
        }

        return 1;
    }

    private static int TryApplyOrientation(string device, int targetOrientation)
    {
        DEVMODE dm = new DEVMODE();
        dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
        if (EnumDisplaySettingsEx(device, ENUM_CURRENT_SETTINGS, ref dm, 0) == 0)
            return -1;

        if (((dm.dmDisplayOrientation ^ targetOrientation) & 1) != 0)
        {
            int tmp = dm.dmPelsWidth;
            dm.dmPelsWidth = dm.dmPelsHeight;
            dm.dmPelsHeight = tmp;
        }

        dm.dmDisplayOrientation = targetOrientation;
        dm.dmFields |= (DM_DISPLAYORIENTATION | DM_PELSWIDTH | DM_PELSHEIGHT);

        int res = ChangeDisplaySettingsEx(device, ref dm, IntPtr.Zero, CDS_UPDATEREGISTRY, IntPtr.Zero);
        if (res != DISP_CHANGE_SUCCESSFUL && res != DISP_CHANGE_BADMODE)
        {
            res = ChangeDisplaySettingsEx(device, ref dm, IntPtr.Zero, 0, IntPtr.Zero);
        }
        return res;
    }

    private static void AttachConsoleIfNeeded()
    {
        try
        {
            if (!Console.IsOutputRedirected)
                AttachConsole(ATTACH_PARENT_PROCESS);
        }
        catch { }
    }
}
