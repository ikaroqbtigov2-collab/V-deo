// Conexão pela web (HTTP + WebSocket), para hospedagens que só aceitam sites, e cópia das contas nos celulares.
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

namespace PixelServer
{
    /// Fluxo de bytes dentro de mensagens WebSocket binárias (RFC 6455).
    public sealed class WsStream : Stream
    {
        readonly Stream s; readonly TcpClient tcp; readonly bool client; long left; bool masked; int mp; readonly byte[] mask = new byte[4]; readonly object wl = new object(); readonly RNGCryptoServiceProvider rng = new RNGCryptoServiceProvider();
        public WsStream(Stream st, TcpClient c, bool isClient) { s = st; tcp = c; client = isClient; }
        byte One() { int b = s.ReadByte(); if (b < 0) throw new IOException("fim"); return (byte)b; }
        void Head()
        {
            while (true)
            {
                int a = One(), b = One(), op = a & 15; long n = b & 127; if (n == 126) n = One() << 8 | One(); else if (n == 127) { n = 0; for (int i = 0; i < 8; i++) n = n << 8 | One(); }
                if (n < 0 || n > 1 << 20) throw new IOException("mensagem grande demais"); masked = (b & 128) != 0; if (masked) for (int i = 0; i < 4; i++) mask[i] = One(); mp = 0;
                if (op <= 2) { left = n; if (n > 0) return; continue; }
                if (n > 125) throw new IOException("controle"); var d = new byte[n]; for (int i = 0; i < n; i++) { d[i] = One(); if (masked) d[i] ^= mask[i & 3]; }
                if (op == 8) throw new IOException("fechado"); if (op == 9) Frame(10, d, 0, d.Length);
            }
        }
        public override int Read(byte[] b, int o, int n)
        { if (n == 0) return 0; if (left == 0) Head(); int r = s.Read(b, o, (int)Math.Min(n, left)); if (r <= 0) return 0; if (masked) for (int i = 0; i < r; i++) b[o + i] ^= mask[mp++ & 3]; left -= r; return r; }
        void Frame(int op, byte[] b, int o, int n)
        {
            var m = new MemoryStream(n + 14); m.WriteByte((byte)(128 | op)); int k = client ? 128 : 0;
            if (n < 126) m.WriteByte((byte)(k | n)); else if (n < 65536) { m.WriteByte((byte)(k | 126)); m.WriteByte((byte)(n >> 8)); m.WriteByte((byte)n); } else throw new IOException("mensagem grande demais");
            if (client) { var x = new byte[4]; rng.GetBytes(x); m.Write(x, 0, 4); for (int i = 0; i < n; i++) m.WriteByte((byte)(b[o + i] ^ x[i & 3])); } else m.Write(b, o, n);
            var d = m.ToArray(); lock (wl) { s.Write(d, 0, d.Length); s.Flush(); }
        }
        public override void Write(byte[] b, int o, int n) { if (n > 0) Frame(2, b, o, n); }
        public override void Flush() { }
        public override void Close() { try { tcp.Close(); } catch { } }
        public override bool CanRead { get { return true; } } public override bool CanWrite { get { return true; } } public override bool CanSeek { get { return false; } }
        public override long Length { get { throw new NotSupportedException(); } } public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
        public override long Seek(long a, SeekOrigin b) { throw new NotSupportedException(); } public override void SetLength(long a) { throw new NotSupportedException(); }

        static string Accept(string key) { using (var h = new SHA1Managed()) return Convert.ToBase64String(h.ComputeHash(Encoding.ASCII.GetBytes(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"))); }
        static string[] Headers(Stream s)
        { var b = new StringBuilder(); while (true) { int c = s.ReadByte(); if (c < 0) throw new IOException("fim"); b.Append((char)c); int n = b.Length; if (n > 16384) throw new IOException("cabeçalho"); if (c == '\n' && n > 3 && b[n - 2] == '\r' && b[n - 3] == '\n') return b.ToString().Split(new[] { "\r\n" }, StringSplitOptions.RemoveEmptyEntries); } }
        static string Get(string[] h, string name) { for (int i = 1; i < h.Length; i++) { int k = h[i].IndexOf(':'); if (k > 0 && string.Equals(h[i].Substring(0, k), name, StringComparison.OrdinalIgnoreCase)) return h[i].Substring(k + 1).Trim(); } return ""; }
        public static WsStream Connect(Stream s, TcpClient c, string host)
        {
            var r = new byte[16]; new RNGCryptoServiceProvider().GetBytes(r); string key = Convert.ToBase64String(r);
            var q = Encoding.ASCII.GetBytes("GET /jogo HTTP/1.1\r\nHost: " + host + "\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: " + key + "\r\nSec-WebSocket-Version: 13\r\nUser-Agent: PixelPainter\r\n\r\n"); s.Write(q, 0, q.Length); s.Flush();
            var h = Headers(s); var st = h[0].Split(' '); string code = st.Length > 1 ? st[1] : "?";
            if (code == "404") throw new NoServerException(); if (code != "101" || Get(h, "Sec-WebSocket-Accept") != Accept(key)) throw new IOException("o servidor respondeu " + code);
            return new WsStream(s, c, true);
        }
        /// Atende um acesso: página simples para o navegador, ou null se não for o jogo.
        public static WsStream Serve(TcpClient c, Func<string> page)
        {
            var raw = c.GetStream(); var h = Headers(raw); string key = Get(h, "Sec-WebSocket-Key"); bool head = h[0].StartsWith("HEAD ");
            if (key == "")
            {
                var b = Encoding.UTF8.GetBytes("<!doctype html><html lang=pt-BR><meta charset=utf-8><meta name=viewport content='width=device-width'><title>Pixel Painter</title><body style='background:#1a1c33;color:#fff;font:20px sans-serif;text-align:center;padding:20vh 20px'><h1 style='color:#ffd166'>Servidor do Pixel Painter no ar</h1><p>" + page() + "</p>");
                var o = Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: " + b.Length + "\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"); raw.Write(o, 0, o.Length); if (!head) raw.Write(b, 0, b.Length); raw.Flush(); return null;
            }
            var a = Encoding.ASCII.GetBytes("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + Accept(key) + "\r\n\r\n"); raw.Write(a, 0, a.Length); raw.Flush(); return new WsStream(raw, c, false);
        }
    }
    public sealed class NoServerException : Exception { public NoServerException() : base("não existe servidor com esse endereço") { } }

    /// Junta e divide as mensagens da cópia das contas (tipo Mux.Sync).
    sealed class SyncPipe
    {
        public const int Max = 24 << 20; readonly Mux m; MemoryStream buf; readonly object gate = new object();
        public SyncPipe(Mux x) { m = x; }
        public bool Send(char kind, byte[] d, int pause)
        { lock (gate) { for (int p = 0; ;) { int n = Math.Min(8192, d.Length - p); bool more = p + n < d.Length; if (!m.Send(Mux.Sync, kind | (more ? 256 : 0), d, p, n)) return false; p += n; if (!more) return true; if (pause > 0) Thread.Sleep(pause); } } }
        public byte[] Take(int ch, byte[] d)
        { if (buf == null) buf = new MemoryStream(); buf.Write(d, 0, d.Length); if (buf.Length > Max) throw new IOException("cópia grande demais"); if ((ch & 256) != 0) return null; var r = buf.ToArray(); buf = null; return r; }
        public static byte[] Pack(string name, long mod, byte[] blob)
        { var o = new MemoryStream(); var w = new BinaryWriter(o); var n = Encoding.UTF8.GetBytes(name); w.Write((ushort)n.Length); w.Write(n); w.Write(mod); w.Write(blob); w.Flush(); return o.ToArray(); }
        public static string Unpack(byte[] d, out long mod, out byte[] blob)
        { var r = new BinaryReader(new MemoryStream(d)); int n = r.ReadUInt16(); var name = Encoding.UTF8.GetString(r.ReadBytes(n)); mod = r.ReadInt64(); blob = r.ReadBytes(d.Length - n - 10); return name; }
        public static Dictionary<string, long> List(byte[] d)
        { var r = new Dictionary<string, long>(); foreach (var l in Encoding.UTF8.GetString(d).Split('\n')) { int i = l.LastIndexOf('|'); long v; if (i > 0 && long.TryParse(l.Substring(i + 1), out v)) r[l.Substring(0, i)] = v; } return r; }
        public static byte[] List(Dictionary<string, long> l) { var b = new StringBuilder(); foreach (var k in l) b.Append(k.Key).Append('|').Append(k.Value).Append('\n'); return Encoding.UTF8.GetBytes(b.ToString()); }
    }

    /// Lado do servidor: lacra cada registro com uma chave que só ele conhece e aceita de volta o que for mais novo.
    public sealed class Backup
    {
        readonly Store db; readonly byte[] enc, mac;
        public Backup(Store s, string secret) { db = s; using (var h = new HMACSHA256(Encoding.UTF8.GetBytes(secret))) { enc = h.ComputeHash(Encoding.ASCII.GetBytes("copia-aes")); mac = h.ComputeHash(Encoding.ASCII.GetBytes("copia-mac")); } }
        byte[] Tag(string name, long mod, byte[] d, int n) { using (var h = new HMACSHA256(mac)) { var a = SyncPipe.Pack(name, mod, new byte[0]); h.TransformBlock(a, 0, a.Length, a, 0); h.TransformFinalBlock(d, 0, n); return h.Hash; } }
        byte[] Seal(string name, long mod, byte[] d)
        { using (var a = new RijndaelManaged { Key = enc }) { a.GenerateIV(); byte[] c; using (var t = a.CreateEncryptor()) c = t.TransformFinalBlock(d, 0, d.Length); var r = new byte[16 + c.Length + 32]; Buffer.BlockCopy(a.IV, 0, r, 0, 16); Buffer.BlockCopy(c, 0, r, 16, c.Length); Buffer.BlockCopy(Tag(name, mod, r, 16 + c.Length), 0, r, 16 + c.Length, 32); return r; } }
        byte[] Unseal(string name, long mod, byte[] r)
        {
            int n = r.Length - 32; if (n < 32) return null; var t = Tag(name, mod, r, n); int x = 0; for (int i = 0; i < 32; i++) x |= t[i] ^ r[n + i]; if (x != 0) return null;
            var iv = new byte[16]; Buffer.BlockCopy(r, 0, iv, 0, 16); using (var a = new RijndaelManaged { Key = enc, IV = iv }) using (var d = a.CreateDecryptor()) return d.TransformFinalBlock(r, 16, n - 16);
        }
        internal sealed class Session
        {
            readonly Backup b; readonly Mux m; readonly SyncPipe pipe; Dictionary<string, long> known; volatile bool ready; int got;
            public Session(Backup x, Mux y) { b = x; m = y; pipe = new SyncPipe(y); }
            public void Got(int ch, byte[] d)
            {
                d = pipe.Take(ch, d); if (d == null) return; char k = (char)(ch & 255);
                if (k == 'L' && known == null)
                {
                    known = SyncPipe.List(d); var want = new Dictionary<string, long>(); lock (b.db.Gate) foreach (var x in known) if (b.db.Wants(x.Key, x.Value)) want[x.Key] = x.Value;
                    pipe.Send('W', SyncPipe.List(want), 0);
                }
                else if (k == 'F' && !ready)
                {
                    long mod; byte[] blob; string name = SyncPipe.Unpack(d, out mod, out blob); var p = b.Unseal(name, mod, blob); if (p == null) { known.Remove(name); return; }
                    try { lock (b.db.Gate) if (b.db.Import(name, mod, p)) got++; } catch (Exception e) { Log.I("registro da cópia ignorado: " + e.Message); }
                }
                else if (k == 'E' && !ready && known != null) { ready = true; if (got > 0) Log.I("Recuperei " + got + " registros da cópia de um jogador."); pipe.Send('R', new byte[0], 0); var t = new Thread(Push, 192 * 1024); t.IsBackground = true; t.Start(); }
            }
            void Push()
            {
                try
                {
                    while (!m.Dead)
                    {
                        var todo = new List<KeyValuePair<string, long>>(); lock (b.db.Gate) foreach (var x in b.db.Items) { long v; if (!known.TryGetValue(x.Key, out v) || v < x.Value) todo.Add(x); }
                        // Contas primeiro; modelos 3D, que são grandes, por último.
                        todo.Sort((p, q) => { int r = (p.Key[0] == 'S').CompareTo(q.Key[0] == 'S'); return r != 0 ? r : p.Value.CompareTo(q.Value); });
                        foreach (var x in todo) { byte[] d; long mod; lock (b.db.Gate) { if (!b.db.Items.TryGetValue(x.Key, out mod)) continue; d = b.db.Export(x.Key); } if (d == null) { known[x.Key] = mod; continue; } if (!pipe.Send('F', SyncPipe.Pack(x.Key, mod, b.Seal(x.Key, mod, d)), 40)) return; known[x.Key] = mod; }
                        Thread.Sleep(2000);
                    }
                }
                catch (Exception e) { Log.I("cópia interrompida: " + e.Message); }
            }
        }
    }

    /// Lado do celular: guarda os registros lacrados numa pasta e devolve ao servidor quando ele volta vazio.
    sealed class BackupFolder
    {
        readonly string dir; readonly Dictionary<string, long> have = new Dictionary<string, long>(); SyncPipe pipe; public readonly ManualResetEvent Ready = new ManualResetEvent(false);
        public BackupFolder(string d)
        {
            dir = d; if (dir == null) return;
            try { Directory.CreateDirectory(dir); foreach (var f in Directory.GetFiles(dir, "*.pxb")) try { using (var s = File.OpenRead(f)) { var r = new BinaryReader(s); int n = r.ReadUInt16(); var name = Encoding.UTF8.GetString(r.ReadBytes(n)); long mod = r.ReadInt64(); if (PathOf(name) == f) have[name] = mod; } } catch (Exception) { } } catch (Exception) { dir = null; }
        }
        string PathOf(string name) { using (var h = new SHA1Managed()) return Path.Combine(dir, BitConverter.ToString(h.ComputeHash(Encoding.UTF8.GetBytes(name))).Replace("-", "") + ".pxb"); }
        public void Begin(Mux m) { Ready.Reset(); pipe = new SyncPipe(m); pipe.Send('L', SyncPipe.List(have), 0); }
        public void Got(int ch, byte[] d)
        {
            d = pipe.Take(ch, d); if (d == null) return; char k = (char)(ch & 255);
            if (k == 'W') { foreach (var x in SyncPipe.List(d).Keys) if (have.ContainsKey(x)) try { pipe.Send('F', File.ReadAllBytes(PathOf(x)), 0); } catch (Exception) { } pipe.Send('E', new byte[0], 0); }
            else if (k == 'R') Ready.Set();
            else if (k == 'F' && dir != null)
                try
                {
                    long mod; byte[] b; string n = SyncPipe.Unpack(d, out mod, out b), f = PathOf(n); File.WriteAllBytes(f + ".tmp", d); if (File.Exists(f)) File.Delete(f); File.Move(f + ".tmp", f); have[n] = mod;
                    string gone = n.StartsWith("X:") ? n.Substring(2) : null; long old; if (gone != null && have.TryGetValue(gone, out old) && old <= mod) { have.Remove(gone); File.Delete(PathOf(gone)); }
                }
                catch (Exception) { }
        }
    }
}
