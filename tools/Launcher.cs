using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static void Main()
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        foreach (string version in new string[] {"v0.5.4", "v0.5.3", "v0.5.2", "v0.5.1", "v0.5.0", "v0.4.1", "v0.4", "v0.3", "v0.2", ""})
        {
            string packed = Path.Combine(root, "build", version, "Emberhold.exe");
            if (!File.Exists(packed) || !File.Exists(Path.ChangeExtension(packed, ".pck"))) continue;
            var packedStart = new ProcessStartInfo(packed);
            packedStart.Arguments = "--windowed --resolution 1440x900 --log-file \"" + Path.Combine(root, "game", "playtest-" + version + ".log") + "\"";
            packedStart.WorkingDirectory = Path.GetDirectoryName(packed);
            packedStart.UseShellExecute = false;
            packedStart.CreateNoWindow = true;
            Process.Start(packedStart);
            return;
        }
        string engine = Path.Combine(root, "tools", "godot", "Godot_v4.5.1-stable_win64.exe");
        string project = Path.Combine(root, "game");
        if (!File.Exists(engine) || !File.Exists(Path.Combine(project, "project.godot")))
        {
            MessageBox.Show("请保留游戏目录中的 game 和 tools 文件夹，再启动游戏。", "余烬围城", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }
        var start = new ProcessStartInfo(engine);
        start.Arguments = "--path \"" + project + "\" --windowed --resolution 1440x900 --log-file \"" + Path.Combine(project, "playtest.log") + "\"";
        start.WorkingDirectory = root;
        start.UseShellExecute = false;
        start.CreateNoWindow = true;
        Process.Start(start);
    }
}
