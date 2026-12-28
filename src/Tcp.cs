// Base dos dois serviços TCP do jogo: linhas de texto UTF-8.
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace PixelServer
{
    public sealed class LineReader
    {
        readonly Stream s; readonly byte[] b = new byte[8192]; int p, n; readonly int max;
        public LineReader(Stream st, int maxLine) { s = st; max = maxLine; }
        public string Read()
        {
            var m = new MemoryStream();
            while (true)
            {
                if (p == n) { n = s.Read(b, 0, b.Length); p = 0; if (n <= 0) { n = 0; return null; } }
                int i = Array.IndexOf(b, (byte)10, p, n - p), end = i < 0 ? n : i;
                m.Write(b, p, end - p); p = i < 0 ? n : i + 1;
                if (m.Length > max) throw new IOException("linha longa demais");
                if (i >= 0) return Encoding.UTF8.GetString(m.ToArray()).TrimEnd('\r');
            }
        }
    }
    public sealed class TcpHost
    {
        readonly TcpListener l; readonly Action<TcpClient> work; volatile bool run = true; readonly HashSet<TcpClient> live = new HashSet<TcpClient>();
        public TcpHost(IPAddress ip, int port, Action<TcpClient> w) { work = w; l = new TcpListener(ip, port); l.Start(100); var t = new Thread(Loop); t.IsBackground = true; t.Name = "tcp-" + port; t.Start(); }
        void Loop()
        {
            while (run)
            {
                TcpClient c; try { c = l.AcceptTcpClient(); } catch { if (run) Thread.Sleep(50); continue; }
                lock (live) { if (live.Count >= 400) { c.Close(); continue; } live.Add(c); }
                var t = new Thread(() =>
                {
                    try { c.NoDelay = true; c.SendTimeout = 15000; work(c); } catch (Exception e) { if (!(e is IOException || e is SocketException || e is ObjectDisposedException)) Log.I("erro: " + e.Message); }
                    finally { try { c.Close(); } catch { } lock (live) live.Remove(c); }
                }, 256 * 1024); t.IsBackground = true; t.Start();
            }
        }
        public void Stop() { run = false; try { l.Stop(); } catch { } lock (live) foreach (var c in live) try { c.Close(); } catch { } }
        public static void Send(Stream s, string line) { var d = Encoding.UTF8.GetBytes(line.Replace("\r", "").Replace("\n", " ") + "\n"); s.Write(d, 0, d.Length); s.Flush(); }
    }
}
