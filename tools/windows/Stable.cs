// Windows-only opt-in launcher for the Intel integrated Vulkan driver.
// The renderer is chosen before any game script runs. Change only the child
// environment. Never change global GPU selection or request elevation.
using System;
using System.Diagnostics;
using System.IO;
using System.Security.Principal;
using System.Windows.Forms;
using Microsoft.Win32;
[assembly:System.Reflection.AssemblyTitle("White Corridor · ECO")]
[assembly:System.Reflection.AssemblyVersion("2.2.0.0")]

static class Stable {
    const string Adapters = @"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}";

    static string IntelDriver() {
        string store = Path.Combine(Environment.SystemDirectory, @"DriverStore\FileRepository") + @"\";
        using (var key = Registry.LocalMachine.OpenSubKey(Adapters)) {
            if (key == null) return null;
            foreach (string sub in key.GetSubKeyNames()) {
                int index;
                if (!Int32.TryParse(sub, out index)) continue;
                using (var gpu = key.OpenSubKey(sub)) {
                    if (gpu == null) continue;
                    string id = Convert.ToString(gpu.GetValue("MatchingDeviceId", ""));
                    string desc = Convert.ToString(gpu.GetValue("DriverDesc", ""));
                    if (!id.StartsWith(@"PCI\VEN_8086&", StringComparison.OrdinalIgnoreCase)) continue;
                    if (desc.IndexOf("UHD",StringComparison.OrdinalIgnoreCase)<0 &&
                        desc.IndexOf("Iris",StringComparison.OrdinalIgnoreCase)<0 &&
                        desc.IndexOf("HD Graphics",StringComparison.OrdinalIgnoreCase)<0) continue;
                    var raw = gpu.GetValue("VulkanDriverName");
                    foreach (var value in (raw as string[]) ?? new [] {raw as string}) {
                        if (String.IsNullOrEmpty(value) || !File.Exists(value)) continue;
                        var full = Path.GetFullPath(value);
                        if (full.StartsWith(store, StringComparison.OrdinalIgnoreCase) &&
                            String.Equals(Path.GetFileName(full),"igvk64.json",StringComparison.OrdinalIgnoreCase))
                            return full;
                    }
                }
            }
        }
        return null;
    }

    [STAThread]
    static int Main(string[] args) {
        bool check = args.Length==1 && args[0]=="--self-check";
        try {
            if (new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator))
                throw new Exception("请使用普通用户启动。管理员模式下无法可靠选择核显。");
            string folder = AppDomain.CurrentDomain.BaseDirectory;
            string game = Path.Combine(folder, "WhiteCorridor.exe");
            if (!File.Exists(game)) throw new Exception("请完整解压游戏，保留同一目录下的 WhiteCorridor.exe。");
            string driver = IntelDriver();
            if (driver == null)
                throw new Exception("此入口需要可用的 Intel UHD 或 Iris 核显 Vulkan 驱动。已停止启动。");
            var start = new ProcessStartInfo(game);
            start.WorkingDirectory = folder;
            start.UseShellExecute = false;
            start.EnvironmentVariables["VK_DRIVER_FILES"] = driver;
            start.EnvironmentVariables["VK_ICD_FILENAMES"] = driver;
            start.Arguments = "--windowed --resolution 1280x720 --rendering-driver vulkan --rendering-method mobile";
            if (check) start.Arguments += " --position 30000,30000 --audio-driver Dummy --log-file \"" +
                Path.Combine(folder, "eco-check.log") + "\" -- --stable-video --verify-assets";
            else {
                start.Arguments += " -- --stable-video";
                if (Array.IndexOf(args, "--no-frame-log") >= 0) start.Arguments += " --no-frame-log";
            }
            using (var child = Process.Start(start)) {
                if (child == null) throw new Exception("无法启动游戏。");
                if (check) { child.WaitForExit(); return child.ExitCode; }
            }
            return 0;
        } catch (Exception ex) {
            if (!check) MessageBox.Show(ex.Message,"白色走廊 · 核显模式",MessageBoxButtons.OK,MessageBoxIcon.Warning);
            return 1;
        }
    }
}
