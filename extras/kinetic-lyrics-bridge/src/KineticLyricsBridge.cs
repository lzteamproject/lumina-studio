using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace KineticLyricsBridge
{
    static class Program
    {
        private const int DefaultPort = 38372;
        private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
        private const string AppName = "KineticLyricsYtmBridge";

        private static int _port = DefaultPort;
        private static readonly object _lock = new object();
        private static string _lastStateJson = "{}";
        private static string _currentSongLabel = "Aguardando YouTube Music...";
        private static readonly List<SseClient> _clients = new List<SseClient>();
        private static volatile bool _running = true;
        private static TcpListener _listener;
        private static NotifyIcon _trayIcon;
        private static ToolStripMenuItem _statusItem;
        private static ToolStripMenuItem _startupItem;
        private static SynchronizationContext _uiCtx;
        private static string _activeProfile = "balanced";

        [DllImport("user32.dll", CharSet = CharSet.Auto)]
        private static extern bool DestroyIcon(IntPtr handle);

        class SseClient
        {
            public TcpClient Tcp;
            public NetworkStream Stream;
            public readonly object WriteLock = new object();
        }

        [STAThread]
        static void Main(string[] args)
        {
            if (args.Length > 0)
            {
                int parsed;
                if (int.TryParse(args[0], out parsed) && parsed >= 1024 && parsed <= 65535)
                    _port = parsed;
            }

            bool createdNew;
            using (var mutex = new Mutex(true, "Local\\KineticLyricsYtmBridge_" + _port, out createdNew))
            {
                if (!createdNew)
                {
                    return;
                }

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);

                var ctx = new BridgeAppContext();
                Application.Run(ctx);
            }
        }

        class BridgeAppContext : ApplicationContext
        {
            public BridgeAppContext()
            {
                _uiCtx = SynchronizationContext.Current ?? new WindowsFormsSynchronizationContext();

                var menu = new ContextMenuStrip();
                _statusItem = new ToolStripMenuItem("Kinetic Lyrics Bridge (porta " + _port + ")") { Enabled = false };
                var trackItem = new ToolStripMenuItem(_currentSongLabel) { Enabled = false, Name = "track" };
                _startupItem = new ToolStripMenuItem("Iniciar com o Windows", null, ToggleStartup)
                {
                    Checked = IsStartupEnabled()
                };
                var exitItem = new ToolStripMenuItem("Sair", null, (s, e) => Shutdown());

                var profileMenu = new ToolStripMenuItem("Perfil do Wallpaper");
                profileMenu.DropDownItems.Add(new ToolStripMenuItem("Ultra-Light (30 FPS)", null, (s, e) => SetWallpaperProfile("ultralight")));
                profileMenu.DropDownItems.Add(new ToolStripMenuItem("Balanced (60 FPS)", null, (s, e) => SetWallpaperProfile("balanced")));
                profileMenu.DropDownItems.Add(new ToolStripMenuItem("Recording / Showcase Ultra", null, (s, e) => SetWallpaperProfile("recording")));

                menu.Items.Add(_statusItem);
                menu.Items.Add(trackItem);
                menu.Items.Add(new ToolStripSeparator());
                menu.Items.Add(profileMenu);
                menu.Items.Add(_startupItem);
                menu.Items.Add(exitItem);

                _trayIcon = new NotifyIcon
                {
                    Icon = CreateIcon(),
                    Text = "Kinetic Lyrics YTM Bridge (:" + _port + ")",
                    ContextMenuStrip = menu,
                    Visible = true
                };

                var serverThread = new Thread(ServerLoop) { IsBackground = true };
                serverThread.Start();

                var heartbeatThread = new Thread(HeartbeatLoop) { IsBackground = true };
                heartbeatThread.Start();
            }

            private void ToggleStartup(object sender, EventArgs e)
            {
                try
                {
                    bool enable = !IsStartupEnabled();
                    using (var key = Registry.CurrentUser.OpenSubKey(RunKeyPath, true))
                    {
                        if (key != null)
                        {
                            if (enable)
                                key.SetValue(AppName, "\"" + Application.ExecutablePath + "\"");
                            else
                                key.DeleteValue(AppName, false);
                        }
                    }
                    _startupItem.Checked = IsStartupEnabled();
                }
                catch { }
            }

            private void Shutdown()
            {
                _running = false;
                try { if (_listener != null) _listener.Stop(); } catch { }
                lock (_lock)
                {
                    foreach (var c in _clients)
                    {
                        try { c.Tcp.Close(); } catch { }
                    }
                    _clients.Clear();
                }
                if (_trayIcon != null)
                {
                    _trayIcon.Visible = false;
                    _trayIcon.Dispose();
                }
                ExitThread();
            }
        }

        private static bool IsStartupEnabled()
        {
            try
            {
                using (var key = Registry.CurrentUser.OpenSubKey(RunKeyPath, false))
                {
                    return key != null && key.GetValue(AppName) != null;
                }
            }
            catch { return false; }
        }

        private static void SetWallpaperProfile(string profile)
        {
            if (profile != "ultralight" && profile != "balanced" && profile != "recording") return;
            _activeProfile = profile;
            BroadcastEvent("{\"type\":\"profile\",\"profile\":\"" + profile + "\"}");
        }

        private static Icon CreateIcon()
        {
            try
            {
                using (var bmp = new Bitmap(32, 32))
                {
                    using (var g = Graphics.FromImage(bmp))
                    {
                        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
                        g.Clear(Color.Transparent);
                        using (var bg = new SolidBrush(Color.FromArgb(255, 230, 33, 70)))
                            g.FillEllipse(bg, 2, 2, 28, 28);
                        using (var font = new Font("Segoe UI", 13, FontStyle.Bold, GraphicsUnit.Pixel))
                        using (var fg = new SolidBrush(Color.White))
                            g.DrawString("KL", font, fg, 5, 7);
                    }
                    IntPtr hIcon = bmp.GetHicon();
                    try
                    {
                        using (var tmp = Icon.FromHandle(hIcon))
                            return (Icon)tmp.Clone();
                    }
                    finally
                    {
                        DestroyIcon(hIcon);
                    }
                }
            }
            catch
            {
                return SystemIcons.Application;
            }
        }

        private static void UpdateTrayStatus()
        {
            int count;
            string song;
            lock (_lock)
            {
                count = _clients.Count;
                song = _currentSongLabel;
            }
            if (_uiCtx == null) return;
            _uiCtx.Post(_ =>
            {
                try
                {
                    if (_trayIcon == null) return;
                    if (_statusItem != null)
                        _statusItem.Text = "Bridge :" + _port + " (" + count + " wallpaper" + (count == 1 ? "" : "s") + ")";
                    if (_trayIcon.ContextMenuStrip != null)
                    {
                        var item = _trayIcon.ContextMenuStrip.Items["track"];
                        if (item != null) item.Text = song.Length > 48 ? song.Substring(0, 48) + "..." : song;
                    }
                    string tip = "Kinetic Lyrics :" + _port + " (" + count + ")\n" + song;
                    _trayIcon.Text = tip.Length > 63 ? tip.Substring(0, 63) : tip;
                }
                catch { }
            }, null);
        }

        private static void ServerLoop()
        {
            try
            {
                _listener = new TcpListener(IPAddress.Loopback, _port);
                _listener.Start();
            }
            catch (Exception ex)
            {
                MessageBox.Show("Nao foi possivel iniciar a porta " + _port + ":\n" + ex.Message,
                    "Kinetic Lyrics Bridge", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return;
            }

            while (_running)
            {
                try
                {
                    var tcp = _listener.AcceptTcpClient();
                    tcp.NoDelay = true;
                    ThreadPool.QueueUserWorkItem(_ => HandleClient(tcp));
                }
                catch
                {
                    if (!_running) break;
                }
            }
        }

        private static void HeartbeatLoop()
        {
            byte[] ping = Encoding.UTF8.GetBytes(": ping\n\n");
            while (_running)
            {
                Thread.Sleep(20000);
                if (!_running) break;
                BroadcastRaw(ping);
            }
        }

        private static void BroadcastEvent(string json)
        {
            string clean = json.Replace("\r", " ").Replace("\n", " ");
            byte[] data = Encoding.UTF8.GetBytes("data: " + clean + "\n\n");
            BroadcastRaw(data);
        }

        private static void BroadcastRaw(byte[] data)
        {
            List<SseClient> snapshot;
            lock (_lock) snapshot = new List<SseClient>(_clients);

            List<SseClient> dead = null;
            foreach (var c in snapshot)
            {
                try
                {
                    lock (c.WriteLock)
                    {
                        c.Stream.Write(data, 0, data.Length);
                        c.Stream.Flush();
                    }
                }
                catch
                {
                    if (dead == null) dead = new List<SseClient>();
                    dead.Add(c);
                }
            }

            if (dead != null)
            {
                lock (_lock)
                {
                    foreach (var d in dead)
                    {
                        _clients.Remove(d);
                        try { d.Tcp.Close(); } catch { }
                    }
                }
                UpdateTrayStatus();
            }
        }

        private static void HandleClient(TcpClient tcp)
        {
            bool keepOpen = false;
            try
            {
                tcp.ReceiveTimeout = 5000;
                tcp.SendTimeout = 5000;
                var stream = tcp.GetStream();

                // Read HTTP headers byte by byte until \r\n\r\n
                var headerBuf = new MemoryStream();
                int b;
                int state = 0;
                while (headerBuf.Length < 16384 && (b = stream.ReadByte()) != -1)
                {
                    headerBuf.WriteByte((byte)b);
                    if ((state == 0 || state == 2) && b == '\r') state++;
                    else if ((state == 1 || state == 3) && b == '\n') state++;
                    else state = (b == '\r') ? 1 : 0;
                    if (state == 4) break;
                }

                if (state != 4) return;

                string headerText = Encoding.ASCII.GetString(headerBuf.ToArray());
                string[] lines = headerText.Split(new[] { "\r\n" }, StringSplitOptions.None);
                if (lines.Length == 0) return;

                string[] reqParts = lines[0].Split(' ');
                if (reqParts.Length < 2) return;
                string method = reqParts[0].ToUpperInvariant();
                string path = reqParts[1];
                int qIdx = path.IndexOf('?');
                if (qIdx >= 0) path = path.Substring(0, qIdx);

                int contentLength = 0;
                string origin = "*";
                for (int i = 1; i < lines.Length; i++)
                {
                    int colon = lines[i].IndexOf(':');
                    if (colon <= 0) continue;
                    string k = lines[i].Substring(0, colon).Trim().ToLowerInvariant();
                    string v = lines[i].Substring(colon + 1).Trim();
                    if (k == "content-length") int.TryParse(v, out contentLength);
                    else if (k == "origin" && !string.IsNullOrEmpty(v)) origin = v;
                }

                string cors =
                    "Access-Control-Allow-Origin: " + origin + "\r\n" +
                    "Access-Control-Allow-Methods: GET, POST, OPTIONS\r\n" +
                    "Access-Control-Allow-Headers: Content-Type\r\n" +
                    "Access-Control-Allow-Private-Network: true\r\n" +
                    "Cache-Control: no-cache\r\n";

                if (method == "OPTIONS")
                {
                    WriteResponse(stream, "204 No Content", "text/plain", cors, "");
                    return;
                }

                if (method == "GET" && path == "/health")
                {
                    int cCount;
                    bool hasTrack;
                    lock (_lock) { cCount = _clients.Count; hasTrack = _lastStateJson.Length > 2; }
                    string body = "{\"ok\":true,\"port\":" + _port + ",\"clients\":" + cCount + ",\"hasTrack\":" + (hasTrack ? "true" : "false") + "}";
                    WriteResponse(stream, "200 OK", "application/json; charset=utf-8", cors, body);
                    return;
                }

                if (method == "GET" && path == "/state")
                {
                    string json;
                    lock (_lock) json = _lastStateJson;
                    WriteResponse(stream, "200 OK", "application/json; charset=utf-8", cors, json);
                    return;
                }

                if (method == "POST" && (path == "/state" || path == "/clear" || path == "/profile" || path == "/config"))
                {
                    string body = "";
                    if (contentLength > 0 && contentLength <= 2 * 1024 * 1024)
                    {
                        byte[] buf = new byte[contentLength];
                        int read = 0;
                        while (read < contentLength)
                        {
                            int n = stream.Read(buf, read, contentLength - read);
                            if (n <= 0) break;
                            read += n;
                        }
                        body = Encoding.UTF8.GetString(buf, 0, read);
                    }

                    if (path == "/profile")
                    {
                        string prof = ExtractJsonField(body, "profile");
                        if (!string.IsNullOrEmpty(prof)) SetWallpaperProfile(prof);
                        WriteResponse(stream, "200 OK", "application/json; charset=utf-8", cors, "{\"ok\":true,\"profile\":\"" + _activeProfile + "\"}");
                        return;
                    }

                    if (path == "/config")
                    {
                        if (!string.IsNullOrWhiteSpace(body) && body.TrimStart().StartsWith("{"))
                            BroadcastEvent(body);
                        WriteResponse(stream, "200 OK", "application/json; charset=utf-8", cors, "{\"ok\":true}");
                        return;
                    }

                    if (path == "/clear")
                    {
                        lock (_lock)
                        {
                            _lastStateJson = "{}";
                            _currentSongLabel = "Aguardando YouTube Music...";
                        }
                        BroadcastEvent("{\"type\":\"clear\"}");
                        UpdateTrayStatus();
                    }
                    else if (!string.IsNullOrWhiteSpace(body) && body.TrimStart().StartsWith("{"))
                    {
                        string title = ExtractJsonField(body, "title");
                        string artist = ExtractJsonField(body, "artist");
                        lock (_lock)
                        {
                            _lastStateJson = body;
                            if (!string.IsNullOrEmpty(title))
                                _currentSongLabel = string.IsNullOrEmpty(artist) ? title : (artist + " - " + title);
                        }
                        BroadcastEvent(body);
                        UpdateTrayStatus();
                    }

                    WriteResponse(stream, "200 OK", "application/json; charset=utf-8", cors, "{\"ok\":true}");
                    return;
                }

                if (method == "GET" && path == "/events")
                {
                    string sseHeader =
                        "HTTP/1.1 200 OK\r\n" +
                        "Content-Type: text/event-stream; charset=utf-8\r\n" +
                        "Connection: keep-alive\r\n" +
                        "X-Accel-Buffering: no\r\n" +
                        cors + "\r\n" +
                        ": connected\n\n";
                    byte[] hBytes = Encoding.UTF8.GetBytes(sseHeader);
                    stream.Write(hBytes, 0, hBytes.Length);

                    string initial;
                    lock (_lock) initial = _lastStateJson;
                    if (!string.IsNullOrEmpty(initial) && initial.Length > 2)
                    {
                        byte[] initBytes = Encoding.UTF8.GetBytes("data: " + initial.Replace("\r", " ").Replace("\n", " ") + "\n\n");
                        stream.Write(initBytes, 0, initBytes.Length);
                    }
                    stream.Flush();

                    tcp.ReceiveTimeout = Timeout.Infinite;
                    var client = new SseClient { Tcp = tcp, Stream = stream };
                    lock (_lock) _clients.Add(client);
                    UpdateTrayStatus();
                    keepOpen = true;
                    return;
                }

                WriteResponse(stream, "404 Not Found", "application/json", cors, "{\"error\":\"not_found\"}");
            }
            catch { }
            finally
            {
                if (!keepOpen)
                {
                    try { tcp.Close(); } catch { }
                }
            }
        }

        private static void WriteResponse(NetworkStream stream, string status, string contentType, string extraHeaders, string body)
        {
            byte[] bodyBytes = Encoding.UTF8.GetBytes(body ?? "");
            string header =
                "HTTP/1.1 " + status + "\r\n" +
                "Content-Type: " + contentType + "\r\n" +
                "Content-Length: " + bodyBytes.Length + "\r\n" +
                "Connection: close\r\n" +
                extraHeaders + "\r\n";
            byte[] headerBytes = Encoding.UTF8.GetBytes(header);
            stream.Write(headerBytes, 0, headerBytes.Length);
            if (bodyBytes.Length > 0) stream.Write(bodyBytes, 0, bodyBytes.Length);
            stream.Flush();
        }

        private static string ExtractJsonField(string json, string field)
        {
            try
            {
                string pat = "\"" + field + "\"";
                int idx = json.IndexOf(pat, StringComparison.Ordinal);
                if (idx < 0) return "";
                int colon = json.IndexOf(':', idx + pat.Length);
                if (colon < 0) return "";
                int q1 = json.IndexOf('"', colon + 1);
                if (q1 < 0) return "";
                var sb = new StringBuilder();
                for (int i = q1 + 1; i < json.Length && sb.Length < 80; i++)
                {
                    char c = json[i];
                    if (c == '\\' && i + 1 < json.Length)
                    {
                        char nx = json[++i];
                        if (nx == '"' || nx == '\\' || nx == '/') sb.Append(nx);
                        else if (nx == 'n') sb.Append(' ');
                    }
                    else if (c == '"') break;
                    else sb.Append(c);
                }
                return sb.ToString();
            }
            catch { return ""; }
        }
    }
}
