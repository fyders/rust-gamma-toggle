# Переключение гаммы по клавише P: 1.00 <-> 2.80
# Ctrl+Alt+P — выход (гамма возвращается к 1.00)
# Клавиша P не блокируется: в игре и в чате она работает как обычно.

$GammaA = 1.00
$GammaB = 2.80

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class Gamma {
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [DllImport("gdi32.dll")]  static extern bool SetDeviceGammaRamp(IntPtr hDC, ushort[] ramp);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);

    // Та же формула, что у ползунка «Гамма» в панели NVIDIA: out = in^(1/gamma)
    public static bool Set(double gamma) {
        ushort[] ramp = new ushort[3 * 256];
        for (int i = 0; i < 256; i++) {
            double v = Math.Pow(i / 255.0, 1.0 / gamma) * 65535.0;
            if (v > 65535) v = 65535;
            ushort u = (ushort)Math.Round(v);
            ramp[i] = u; ramp[256 + i] = u; ramp[512 + i] = u;
        }
        IntPtr dc = GetDC(IntPtr.Zero);
        bool ok = SetDeviceGammaRamp(dc, ramp);
        ReleaseDC(IntPtr.Zero, dc);
        return ok;
    }
}
"@

# Не даём запустить две копии
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'RustGammaToggle', [ref]$created)
if (-not $created) { exit }

$VK_P = 0x50; $VK_CTRL = 0x11; $VK_ALT = 0x12
function Down($vk) { ([Gamma]::GetAsyncKeyState($vk) -band 0x8000) -ne 0 }

$current = $GammaA
[void][Gamma]::Set($current)
$wasDown = $false

try {
    while ($true) {
        $isDown = Down $VK_P
        if ($isDown -and -not $wasDown) {
            if ((Down $VK_CTRL) -and (Down $VK_ALT)) { break }
            if ($current -eq $GammaA) { $current = $GammaB } else { $current = $GammaA }
            [void][Gamma]::Set($current)
        }
        $wasDown = $isDown
        Start-Sleep -Milliseconds 15
    }
}
finally {
    [void][Gamma]::Set(1.0)
    $mutex.ReleaseMutex()
}
