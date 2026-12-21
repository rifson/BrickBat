using System;
using System.Diagnostics;
using System.IO;

// databricks.exe for tests: runs "python fakecli.py <the same raw arguments>" with the same
// stdin, stdout and stderr, and returns its exit code. Never calls a real workspace.
class Shim {
  static int Main() {
    string cl = Environment.CommandLine;
    int i = 0;
    if (cl.Length > 0 && cl[0] == '"') {
      i = cl.IndexOf('"', 1);
      i = (i < 0) ? cl.Length : i + 1;
    } else {
      while (i < cl.Length && cl[i] != ' ' && cl[i] != '\t') i++;
    }
    string rest = i < cl.Length ? cl.Substring(i) : "";
    string dir = AppDomain.CurrentDomain.BaseDirectory;
    string py = Environment.GetEnvironmentVariable("FAKECLI_PYTHON");
    if (string.IsNullOrEmpty(py)) py = "python";
    var psi = new ProcessStartInfo(py, "\"" + Path.Combine(dir, "fakecli.py") + "\"" + rest);
    psi.UseShellExecute = false;
    var p = Process.Start(psi);
    p.WaitForExit();
    return p.ExitCode;
  }
}
