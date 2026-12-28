// Túnel: leva todas as portas do jogo (2 TCP + 3 UDP) por uma única conexão TCP criptografada.
// Assim o jogo passa por um retransmissor público ou por uma VPS com uma só porta aberta.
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
    public sealed class TunnelAddress
    {
        public const string DefaultRelay = "bore.pub"; const string Alphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
        public string Host, Pin; public int Port; public bool Web, Tls = true;
        public static string NewPin() { var b = new byte[7]; new RNGCryptoServiceProvider().GetBytes(b); var s = ""; foreach (var x in b) s += Alphabet[x % Alphabet.Length]; return s; }
        public static string Code(string host, int port, string pin) { return (host == DefaultRelay ? "" : host + ":") + port + "-" + pin; }
        // "43211-ABCDEFG" (sala pelo retransmissor) ou "endereco:5100-ABCDEFG" (servidor próprio). Outro formato devolve null.
        public static TunnelAddress Parse(string s)
        {
            s = (s ?? "").Trim().Replace(" ", ""); int d = s.LastIndexOf('-'); if (d <= 0 || s.Length - d - 1 < 6) return null; var a = new TunnelAddress { Pin = s.Substring(d + 1).ToUpperInvariant(), Host = DefaultRelay }; foreach (char c in a.Pin) if (!(c >= 'A' && c <= 'Z' || c >= '0' && c <= '9')) return null;
            string h = s.Substring(0, d);
            // "nome.onrender.com-PIN": servidor hospedado como site.
            if (h.StartsWith("https://", StringComparison.OrdinalIgnoreCase)) { a.Web = true; h = h.Substring(8); } else if (h.StartsWith("http://", StringComparison.OrdinalIgnoreCase)) { a.Web = true; a.Tls = false; h = h.Substring(7); } h = h.TrimEnd('/');
            if (h.IndexOf('.') > 0 && h.IndexOf(':') < 0) { a.Web = true; a.Host = h.ToLowerInvariant(); a.Port = a.Tls ? 443 : 80; return a; } int k = h.LastIndexOf(':'); if (k == 0) return null; if (k > 0) { a.Host = h.Substring(0, k); h = h.Substring(k + 1); } return int.TryParse(h, out a.Port) && a.Port > 0 && a.Port < 65536 ? a : null;
        }
    }

    // Conexão cifrada (DH + PIN, AES-256-CBC, HMAC-SHA256) que carrega vários canais.
    public sealed class Mux
    {
        public const byte Open = 1, Data = 2, Close = 3, Udp = 4, Ping = 5, Sync = 6; const int MaxRecord = 16384 + 64;
        readonly Stream s; readonly byte[] outKey, inKey, outMac, inMac; ulong outSeq, inSeq; readonly RijndaelManaged aes = new RijndaelManaged { Padding = PaddingMode.PKCS7 };
        readonly Queue<byte[]> q = new Queue<byte[]>(); int queued; volatile bool dead; public Action<byte, int, byte[]> OnMessage; public bool Dead { get { return dead; } }

        static byte[] Read(Stream s, int n) { var b = new byte[n]; int p = 0; while (p < n) { int r = s.Read(b, p, n - p); if (r <= 0) throw new IOException("fim"); p += r; } return b; }
        static byte[] Mac(byte[] key, params byte[][] parts) { using (var h = new HMACSHA256(key)) { var m = new MemoryStream(); foreach (var p in parts) m.Write(p, 0, p.Length); return h.ComputeHash(m.ToArray()); } }
        static bool Same(byte[] a, byte[] b, int n) { int d = 0; for (int i = 0; i < n; i++) d |= a[i] ^ b[i]; return d == 0; }
        static byte[] Pad(byte[] k) { var r = new byte[96]; Buffer.BlockCopy(k, 0, r, 96 - k.Length, k.Length); return r; }
        static readonly byte[] Hello = Encoding.ASCII.GetBytes("PXT1");

        public Mux(Stream st, string pin, bool server)
        {
            s = st; byte[] pub, secret = Crypto.NewSecret(out pub), mine = Pad(pub), other;
            if (server) { if (!Same(Read(s, 4), Hello, 4)) throw new IOException("não é o jogo"); other = Read(s, 96); s.Write(mine, 0, 96); s.Flush(); }
            else { s.Write(Hello, 0, 4); s.Write(mine, 0, 96); s.Flush(); other = Read(s, 96); }
            byte[] c = server ? other : mine, v = server ? mine : other, pk = new Rfc2898DeriveBytes(pin, Encoding.ASCII.GetBytes("pixel-tunel"), 3000).GetBytes(32);
            byte[] key = Mac(pk, Crypto.Combine(secret, other), c, v); Func<string, byte[]> k = n => Mac(key, Encoding.ASCII.GetBytes(n));
            // Quem entra prova o PIN primeiro; só então o servidor responde.
            if (server) { bool ok = Same(Read(s, 32), k("prova-c"), 32); if (!ok) { Thread.Sleep(1000); s.WriteByte(0); s.Flush(); throw new UnauthorizedAccessException("PIN errado"); } s.WriteByte(1); s.Write(k("prova-s"), 0, 32); s.Flush(); }
            else { s.Write(k("prova-c"), 0, 32); s.Flush(); if (Read(s, 1)[0] != 1) throw new UnauthorizedAccessException("PIN errado"); if (!Same(Read(s, 32), k("prova-s"), 32)) throw new UnauthorizedAccessException("servidor falso"); }
            outKey = k(server ? "aes-s" : "aes-c"); inKey = k(server ? "aes-c" : "aes-s"); outMac = k(server ? "mac-s" : "mac-c"); inMac = k(server ? "mac-c" : "mac-s");
        }
        static byte[] Num(ulong n) { var b = new byte[8]; for (int i = 0; i < 8; i++) b[i] = (byte)(n >> (56 - 8 * i)); return b; }
        static byte[] Iv(byte[] key, ulong seq) { var h = Mac(key, Num(seq), Hello); Array.Resize(ref h, 16); return h; }

        // UDP perdido o jogo reenvia; dados TCP esperam a fila esvaziar.
        public bool Send(byte type, int chan, byte[] d, int off, int len)
        {
            var m = new byte[5 + len]; m[0] = type; m[1] = (byte)(chan >> 8); m[2] = (byte)chan; m[3] = (byte)(len >> 8); m[4] = (byte)len; if (len > 0) Buffer.BlockCopy(d, off, m, 5, len);
            lock (q) { if (type == Udp && queued > 384 * 1024) return false; while ((type == Data && queued > 256 * 1024 || type == Sync && queued > 48 * 1024) && !dead) Monitor.Wait(q, 1000); if (dead) return false; q.Enqueue(m); queued += m.Length; Monitor.PulseAll(q); return true; }
        }
        public void Kill() { dead = true; lock (q) Monitor.PulseAll(q); try { s.Close(); } catch { } }
        void Writer()
        {
            try
            {
                while (!dead)
                {
                    var rec = new MemoryStream();
                    lock (q)
                    {
                        if (q.Count == 0) Monitor.Wait(q, 4000); if (dead) return;
                        if (q.Count == 0) rec.Write(new byte[] { Ping, 0, 0, 0, 0 }, 0, 5);
                        while (q.Count > 0 && (rec.Length == 0 || rec.Length + q.Peek().Length <= 16000)) { var m = q.Dequeue(); queued -= m.Length; rec.Write(m, 0, m.Length); } Monitor.PulseAll(q);
                    }
                    var b = rec.ToArray(); byte[] ct; using (var e = aes.CreateEncryptor(outKey, Iv(outMac, outSeq))) ct = e.TransformFinalBlock(b, 0, b.Length); var mac = Mac(outMac, Num(outSeq), ct); outSeq++;
                    var o = new byte[2 + ct.Length + 16]; o[0] = (byte)(ct.Length >> 8); o[1] = (byte)ct.Length; Buffer.BlockCopy(ct, 0, o, 2, ct.Length); Buffer.BlockCopy(mac, 0, o, 2 + ct.Length, 16); s.Write(o, 0, o.Length); s.Flush();
                }
            }
            catch (Exception) { } finally { Kill(); }
        }
        // Fica lendo até a conexão cair.
        public void Run()
        {
            var w = new Thread(Writer); w.IsBackground = true; w.Start(); var aesIn = new RijndaelManaged { Padding = PaddingMode.PKCS7 };
            try
            {
                while (!dead)
                {
                    var h = Read(s, 2); int n = h[0] << 8 | h[1]; if (n == 0 || n % 16 != 0 || n > MaxRecord) throw new IOException("registro"); var ct = Read(s, n); var mac = Read(s, 16); if (!Same(mac, Mac(inMac, Num(inSeq), ct), 16)) throw new IOException("assinatura");
                    byte[] b; using (var d = aesIn.CreateDecryptor(inKey, Iv(inMac, inSeq))) b = d.TransformFinalBlock(ct, 0, n); inSeq++;
                    for (int p = 0; p < b.Length;) { if (p + 5 > b.Length) throw new IOException("quadro"); int len = b[p + 3] << 8 | b[p + 4]; if (len > b.Length - p - 5) throw new IOException("quadro"); var m = new byte[len]; Buffer.BlockCopy(b, p + 5, m, 0, len); if (b[p] != Ping) OnMessage(b[p], b[p + 1] << 8 | b[p + 2], m); p += 5 + len; }
                }
            }
            finally { Kill(); }
        }
        // Copia uma conexão TCP local para dentro do canal.
        public void Pump(TcpClient c, int chan, Action end)
        { var t = new Thread(() => { try { var st = c.GetStream(); var b = new byte[8192]; int n; while ((n = st.Read(b, 0, b.Length)) > 0) if (!Send(Data, chan, b, 0, n)) break; } catch (Exception) { } Send(Close, chan, null, 0, 0); end(); try { c.Close(); } catch { } }, 128 * 1024); t.IsBackground = true; t.Start(); }
        public static readonly int[] TcpPorts = { Server.DataPort, Server.ChatPort }, UdpPorts = { Server.NamePort, Server.MasterPort, Server.GamePort };
        public static void Quiet(Socket s) { try { s.IOControl(-1744830452, new byte[4], null); } catch { } }
    }

    public sealed class TunnelServer
    {
        public readonly string Pin; readonly IPAddress local; readonly HashSet<Mux> live = new HashSet<Mux>(); int pending, fails, failTick; volatile bool stopped;
        public TunnelServer(string pin, IPAddress target) { Pin = pin; local = target; }
        public int Count { get { lock (live) return live.Count; } }
        public void Stop() { stopped = true; lock (live) foreach (var m in new List<Mux>(live)) m.Kill(); }

        public Backup Copies; public void Handle(TcpClient c) { Handle(c, null); }
        /// Com "web", a conexão chega como site: abre a página ou vira o túnel.
        public void Handle(TcpClient c, Func<string> web)
        {
            lock (live) { if (stopped || live.Count >= 64 || pending >= 24) return; pending++; } Mux m = null; bool counted = true;
            try
            {
                c.NoDelay = true; c.ReceiveTimeout = 10000; c.SendTimeout = 15000;
                // Muitas tentativas erradas: segura todo mundo um pouco, para ninguém adivinhar o PIN.
                if (Environment.TickCount - failTick > 60000) fails = 0; if (fails > 30) Thread.Sleep(3000);
                Stream st = web == null ? (Stream)c.GetStream() : WsStream.Serve(c, web); if (st == null) return;
                try { m = new Mux(st, Pin, true); } catch (UnauthorizedAccessException) { fails++; failTick = Environment.TickCount; Log.I("Tentativa com PIN errado."); return; }
                lock (live) { pending--; counted = false; live.Add(m); } c.ReceiveTimeout = 20000; Log.I("Jogador conectado pela internet."); Serve(m);
            }
            finally { lock (live) { if (counted) pending--; if (m != null) live.Remove(m); } }
        }
        sealed class U { public Socket S; public int Last; }
        void Serve(Mux m)
        {
            var tcp = new Dictionary<int, TcpClient>(); var udp = new Dictionary<int, U>(); var copy = Copies == null ? null : new Backup.Session(Copies, m);
            m.OnMessage = (type, ch, d) =>
            {
                TcpClient c;
                if (type == Mux.Open)
                {
                    if (d.Length != 1 || d[0] >= Mux.TcpPorts.Length) return; lock (tcp) if (tcp.Count >= 40 || tcp.ContainsKey(ch)) { m.Send(Mux.Close, ch, null, 0, 0); return; }
                    c = new TcpClient(); try { c.Connect(local, Mux.TcpPorts[d[0]]); c.NoDelay = true; c.SendTimeout = 5000; } catch (SocketException) { m.Send(Mux.Close, ch, null, 0, 0); return; }
                    lock (tcp) tcp[ch] = c; m.Pump(c, ch, () => { lock (tcp) tcp.Remove(ch); });
                }
                else if (type == Mux.Data || type == Mux.Close)
                {
                    lock (tcp) if (!tcp.TryGetValue(ch, out c)) return;
                    try { if (type == Mux.Close) c.Close(); else c.GetStream().Write(d, 0, d.Length); } catch (Exception) { try { c.Close(); } catch { } }
                }
                else if (type == Mux.Sync) { if (copy != null) copy.Got(ch, d); }
                else if (type == Mux.Udp)
                {
                    int port = ch >> 12; if (port >= Mux.UdpPorts.Length) return; U u;
                    lock (udp) if (!udp.TryGetValue(ch, out u)) { if (udp.Count >= 24) return; u = new U { S = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp) }; u.S.ReceiveBufferSize = 1 << 18; Mux.Quiet(u.S); u.S.Connect(new IPEndPoint(local, Mux.UdpPorts[port])); udp[ch] = u; }
                    u.Last = Environment.TickCount; try { u.S.Send(d); } catch (SocketException) { }
                }
            };
            var th = new Thread(() =>
            {
                var b = new byte[4096]; var list = new List<Socket>(); var map = new Dictionary<Socket, int>();
                while (!m.Dead)
                {
                    list.Clear(); map.Clear(); int now = Environment.TickCount;
                    lock (udp) foreach (var k in new List<int>(udp.Keys)) { var u = udp[k]; if (now - u.Last > 60000) { u.S.Close(); udp.Remove(k); } else { list.Add(u.S); map[u.S] = k; } }
                    if (list.Count == 0) { Thread.Sleep(10); continue; }
                    try { Socket.Select(list, null, null, 10000); } catch (Exception) { Thread.Sleep(5); continue; }
                    foreach (var s in list) try { for (int i = 0; i < 64 && s.Available > 0; i++) { int n = s.Receive(b); m.Send(Mux.Udp, map[s], b, 0, n); } } catch (Exception) { }
                }
            }, 128 * 1024); th.IsBackground = true; th.Start();
            try { m.Run(); } catch (Exception) { }
            finally { lock (tcp) foreach (var c in new List<TcpClient>(tcp.Values)) try { c.Close(); } catch { } th.Join(500); lock (udp) foreach (var u in udp.Values) u.S.Close(); Log.I("Jogador da internet saiu."); }
        }
    }

    // Do lado de quem entra: finge ser o servidor em 127.0.0.1 e manda tudo pelo túnel.
    public sealed class TunnelClient
    {
        readonly TunnelAddress to; readonly List<TcpListener> tl = new List<TcpListener>(); readonly List<Socket> us = new List<Socket>(); readonly Dictionary<int, TcpClient> chans = new Dictionary<int, TcpClient>();
        readonly Dictionary<string, int> srcId = new Dictionary<string, int>(); readonly Dictionary<int, EndPoint> srcEp = new Dictionary<int, EndPoint>(); volatile Mux mux; volatile bool stop; int nextChan, nextSrc;
        /// Abre a camada segura (TLS) da hospedagem; quem fornece é o jogo.
        public static Func<TcpClient, string, Stream> Secure; readonly BackupFolder copy;
        public bool Connected { get { var m = mux; return m != null && !m.Dead; } }

        public static TcpClient Dial(string host, int port, int ms)
        { var c = new TcpClient(); try { var r = c.BeginConnect(host, port, null, null); if (!r.AsyncWaitHandle.WaitOne(ms, false)) throw new IOException("tempo esgotado"); c.EndConnect(r); c.NoDelay = true; return c; } catch { try { c.Close(); } catch { } throw; } }
        Mux Link(out TcpClient c) { c = Dial(to.Host, to.Port, 8000); try { c.ReceiveTimeout = to.Web ? 75000 : 12000; c.SendTimeout = 15000; Stream st = c.GetStream(); if (to.Web) { if (to.Tls) st = Secure(c, to.Host); st = WsStream.Connect(st, c, to.Host); } var m = new Mux(st, to.Pin, false); c.ReceiveTimeout = 20000; m.OnMessage = Got; return m; } catch { c.Close(); throw; } }
        // O servidor hospedado de graça dorme quando ninguém joga e leva cerca de um minuto para acordar.
        Mux Wake(out TcpClient c)
        {
            int t0 = Environment.TickCount;
            while (true)
                try { return Link(out c); }
                catch (UnauthorizedAccessException) { throw; } catch (NoServerException) { throw; }
                catch (SocketException e) { if (e.SocketErrorCode == SocketError.HostNotFound || Environment.TickCount - t0 > 150000) throw; Thread.Sleep(3000); }
                catch (Exception) { if (Environment.TickCount - t0 > 150000) throw; Thread.Sleep(3000); }
        }
        public TunnelClient(TunnelAddress a) : this(a, null) { }
        public TunnelClient(TunnelAddress a, string backupDir)
        {
            to = a; TcpClient c; if (a.Web) copy = new BackupFolder(backupDir); var m = a.Web ? Wake(out c) : Link(out c);
            try
            {
                for (int i = 0; i < Mux.TcpPorts.Length; i++) { var l = new TcpListener(IPAddress.Loopback, Mux.TcpPorts[i]); l.Start(50); tl.Add(l); }
                for (int i = 0; i < Mux.UdpPorts.Length; i++) { var s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp); us.Add(s); s.ReceiveBufferSize = 1 << 18; Mux.Quiet(s); s.Bind(new IPEndPoint(IPAddress.Loopback, Mux.UdpPorts[i])); }
            }
            catch { m.Kill(); Stop(); throw; }
            mux = m; for (int i = 0; i < tl.Count; i++) { int k = i; Go(() => Accept(k)); } for (int i = 0; i < us.Count; i++) { int k = i; Go(() => Datagrams(k)); } Go(() => Keep(m, c)); if (copy != null) { copy.Begin(m); if (!copy.Ready.WaitOne(90000, false)) { Stop(); throw new IOException("o servidor demorou para carregar as contas"); } }
        }
        static void Go(ThreadStart a) { var t = new Thread(a, 192 * 1024); t.IsBackground = true; t.Start(); }
        public void Stop() { stop = true; var m = mux; if (m != null) m.Kill(); foreach (var l in tl) try { l.Stop(); } catch { } foreach (var s in us) try { s.Close(); } catch { } }
        // Se a internet piscar, reconecta sozinho.
        void Keep(Mux m, TcpClient c)
        {
            while (!stop)
            {
                try { m.Run(); } catch (Exception) { } lock (chans) { foreach (var x in chans.Values) try { x.Close(); } catch { } chans.Clear(); } try { c.Close(); } catch { }
                for (int wait = 1000; !stop; wait = Math.Min(wait * 2, 10000)) { Thread.Sleep(wait); try { m = Link(out c); mux = m; if (copy != null) { var x = m; Go(() => copy.Begin(x)); } break; } catch (Exception) { } }
            }
            m.Kill();
        }
        void Accept(int k)
        {
            while (!stop)
            {
                TcpClient c; try { c = tl[k].AcceptTcpClient(); } catch (Exception) { if (!stop) Thread.Sleep(50); continue; }
                var m = mux; if (m == null || m.Dead || copy != null && !copy.Ready.WaitOne(20000, false)) { c.Close(); continue; } int ch; c.NoDelay = true;
                lock (chans) { do nextChan = (nextChan + 1) & 0x7fff; while (chans.ContainsKey(nextChan)); ch = nextChan; chans[ch] = c; }
                m.Send(Mux.Open, ch, new[] { (byte)k }, 0, 1); m.Pump(c, ch, () => { lock (chans) { TcpClient cur; if (chans.TryGetValue(ch, out cur) && cur == c) chans.Remove(ch); } });
            }
        }
        void Datagrams(int k)
        {
            var b = new byte[4096];
            while (!stop)
            {
                EndPoint from = new IPEndPoint(IPAddress.Any, 0); int n; try { n = us[k].ReceiveFrom(b, ref from); } catch (Exception) { if (!stop) Thread.Sleep(5); continue; }
                int id; lock (srcId) { string key = k + "/" + from; if (!srcId.TryGetValue(key, out id)) { nextSrc = (nextSrc + 1) & 0xfff; id = k << 12 | nextSrc; if (srcId.Count > 500) { srcId.Clear(); srcEp.Clear(); } srcId[key] = id; srcEp[id] = from; } }
                var m = mux; if (m != null && !m.Dead) m.Send(Mux.Udp, id, b, 0, n);
            }
        }
        void Got(byte type, int ch, byte[] d)
        {
            if (type == Mux.Sync) { if (copy != null) copy.Got(ch, d); return; }
            if (type == Mux.Udp) { EndPoint to; lock (srcId) if (!srcEp.TryGetValue(ch, out to)) return; int k = ch >> 12; if (k < us.Count) try { us[k].SendTo(d, to); } catch (Exception) { } return; }
            TcpClient c; lock (chans) if (!chans.TryGetValue(ch, out c)) return;
            try { if (type == Mux.Close) c.Close(); else if (type == Mux.Data) c.GetStream().Write(d, 0, d.Length); } catch (Exception) { try { c.Close(); } catch { } }
        }
    }

    // Cliente do "bore" (github.com/ekzhang/bore, MIT): empresta uma porta pública e entrega as conexões aqui.
    public sealed class Relay
    {
        public const int Control = 7835; public readonly string Host; readonly TunnelServer srv; readonly Action<int> save; volatile bool stop; TcpClient ctl; int want;
        public volatile int Port; public volatile string Error;
        public Relay(string host, int port, TunnelServer s, Action<int> onPort) { Host = host; want = port; srv = s; save = onPort; var t = new Thread(Loop, 192 * 1024); t.IsBackground = true; t.Start(); }
        public void Stop() { stop = true; var c = ctl; if (c != null) try { c.Close(); } catch { } }
        static void Put(Stream s, string json) { var b = Encoding.UTF8.GetBytes(json + "\0"); s.Write(b, 0, b.Length); s.Flush(); }
        static string Get(Stream s) { var b = new StringBuilder(); while (true) { int c = s.ReadByte(); if (c < 0) throw new IOException("o retransmissor fechou a conexão"); if (c == 0) return b.ToString(); if (b.Length > 512) throw new IOException("resposta estranha"); b.Append((char)c); } }
        static string Arg(string j) { int i = j.IndexOf(':'); return i < 0 ? "" : j.Substring(i + 1).Trim(' ', '}', '"'); }
        void Loop()
        {
            int busy = 0;
            while (!stop)
            {
                try
                {
                    ctl = TunnelClient.Dial(Host, Control, 8000); ctl.ReceiveTimeout = 15000; ctl.SendTimeout = 10000; var s = ctl.GetStream(); Put(s, "{\"Hello\":" + want + "}"); string r = Get(s);
                    if (r.StartsWith("{\"Error\""))
                    {
                        // A porta de antes pode levar uns segundos para ser solta; depois disso, aceita outra.
                        if (want != 0 && ++busy > 6) { want = 0; busy = 0; } else if (want == 0) Error = Arg(r); ctl.Close(); Thread.Sleep(want == 0 ? 500 : 2000); continue;
                    }
                    int p; if (!r.StartsWith("{\"Hello\"") || !int.TryParse(Arg(r), out p) || p <= 0) throw new IOException("resposta inesperada do retransmissor");
                    busy = 0; if (Port != 0 && Port != p) Log.I("O código da sala mudou."); want = Port = p; Error = null; save(p); Log.I("Sala online aberta em " + Host + ":" + p);
                    while (!stop) { r = Get(s); if (r.StartsWith("{\"Connection\"")) { string id = Arg(r); var t = new Thread(() => Take(id), 256 * 1024); t.IsBackground = true; t.Start(); } else if (r.StartsWith("{\"Error\"")) throw new IOException(Arg(r)); }
                }
                catch (Exception e) { if (!stop) { Error = e.Message; Log.D("retransmissor: " + e.Message); } }
                try { if (ctl != null) ctl.Close(); } catch { } if (!stop) Thread.Sleep(2000);
            }
        }
        void Take(string id)
        { TcpClient c = null; try { c = TunnelClient.Dial(Host, Control, 8000); Put(c.GetStream(), "{\"Accept\":\"" + id + "\"}"); srv.Handle(c); } catch (Exception e) { Log.D("conexão recusada: " + e.Message); } finally { if (c != null) try { c.Close(); } catch { } } }
    }
}
