// Transporte confiável sobre UDP usado pelo Photon (derivado do ENet):
// confirmações, reenvio, ordem por canal e fragmentação de mensagens grandes.
using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Sockets;
using System.Threading;

namespace PixelServer
{
    public static class Log
    {
        public static Action<string> Sink; public static bool Verbose;
        public static void I(string s) { var k = Sink; if (k != null) try { k(s); } catch { } }
        public static void D(string s) { if (Verbose) I(s); }
    }

    public sealed class Peer
    {
        sealed class Cmd { public byte Type, Ch, Flags; public int Seq, USeq; public byte[] Body; public int FirstSent = -1, LastSent, Tries, Rto; public int Start, Count, Num, Total, Off; }
        sealed class Chan
        {
            public int InRel, InUnrel, OutRel, OutUnrel;
            public readonly Dictionary<int, Cmd> Waiting = new Dictionary<int, Cmd>();
        }
        const int Mtu = 1200, MaxFrag = Mtu - 12 - 36, Window = 96;
        const int MaxMessage = 4 * 1024 * 1024;

        readonly UdpHost host; public readonly EndPoint Addr; public readonly int Challenge; public readonly short Id;
        readonly Dictionary<byte, Chan> chans = new Dictionary<byte, Chan>();
        readonly Queue<Cmd> relOut = new Queue<Cmd>(); readonly Queue<Cmd> unrelOut = new Queue<Cmd>();
        readonly List<Cmd> inFlight = new List<Cmd>(); readonly List<byte[]> acks = new List<byte[]>();
        int rtt = 200; public int LastRecv; public bool Closed; bool closing; int closeAt;
        public Crypto Crypto; public object State; // State pertence à camada Photon

        public Peer(UdpHost h, EndPoint a, int challenge, short id) { host = h; Addr = a; Challenge = challenge; Id = id; LastRecv = h.Now; }
        Chan Ch(byte c) { Chan r; if (!chans.TryGetValue(c, out r)) chans[c] = r = new Chan(); return r; }

        void Rel(byte type, byte ch, byte[] body, Cmd frag)
        {
            var c = frag ?? new Cmd(); c.Type = type; c.Ch = ch; c.Flags = 1; c.Body = body; c.Seq = ++Ch(ch).OutRel; relOut.Enqueue(c);
        }
        public void Send(byte[] msg, bool reliable, byte ch)
        {
            if (Closed || closing) return;
            if (msg.Length > MaxFrag)
            {
                int cnt = (msg.Length + MaxFrag - 1) / MaxFrag, start = Ch(ch).OutRel + 1;
                for (int i = 0; i < cnt; i++)
                {
                    int off = i * MaxFrag, n = Math.Min(MaxFrag, msg.Length - off); var part = new byte[n]; Buffer.BlockCopy(msg, off, part, 0, n);
                    Rel(8, ch, part, new Cmd { Start = start, Count = cnt, Num = i, Total = msg.Length, Off = off });
                }
            }
            else if (reliable) Rel(6, ch, msg, null);
            else { var s = Ch(ch); if (unrelOut.Count < 200) unrelOut.Enqueue(new Cmd { Type = 7, Ch = ch, Body = msg, Seq = s.OutRel, USeq = ++s.OutUnrel }); }
        }
        public void Verify()
        { var b = new byte[32]; b[0] = (byte)(Id >> 8); b[1] = (byte)Id; b[2] = Mtu >> 8; b[3] = Mtu & 255; Rel(3, 255, b, null); }
        // Desliga depois de entregar o que está na fila.
        public void Kick() { if (!closing && !Closed) { Rel(4, 255, new byte[0], null); closing = true; closeAt = host.Now + 2000; } }

        public void Receive(byte[] d, int len)
        {
            LastRecv = host.Now;
            int count = d[3], sent = I(d, 4), p = d[2] == 204 ? 16 : 12;
            for (int i = 0; i < count && !Closed; i++)
            {
                if (p + 12 > len) return;
                var c = new Cmd { Type = d[p], Ch = d[p + 1], Flags = d[p + 2], Seq = I(d, p + 8) }; int size = I(d, p + 4);
                if (size < 12 || size > len - p) return;
                int hdr = c.Type == 7 ? 16 : c.Type == 8 ? 32 : c.Type == 1 ? 20 : 12; if (size < hdr) return;
                if ((c.Flags & 1) != 0) Ack(c, sent);
                if (c.Type == 1) Acked(c.Ch, I(d, p + 12), I(d, p + 16));
                else if (c.Type == 4) { Flush(); host.Drop(this, "saiu"); return; }
                else if (c.Type >= 6 && c.Type <= 8)
                {
                    c.Body = new byte[size - hdr]; Buffer.BlockCopy(d, p + hdr, c.Body, 0, c.Body.Length);
                    if (c.Type == 7) { c.USeq = I(d, p + 12); var s = Ch(c.Ch); if (c.USeq > s.InUnrel && c.Seq <= s.InRel) { s.InUnrel = c.USeq; host.Handle(this, c.Body, false, c.Ch); } }
                    else
                    {
                        if (c.Type == 8) { c.Start = I(d, p + 12); c.Count = I(d, p + 16); c.Num = I(d, p + 20); c.Total = I(d, p + 24); c.Off = I(d, p + 28); }
                        InReliable(c);
                    }
                }
                else if (c.Type == 5 || c.Type == 12) { var s = Ch(c.Ch); if (c.Seq > s.InRel) s.InRel = c.Seq; }
                p += size;
            }
        }
        void InReliable(Cmd c)
        {
            var s = Ch(c.Ch); if (c.Seq <= s.InRel || s.Waiting.ContainsKey(c.Seq) || c.Seq > s.InRel + 8192) return;
            s.Waiting[c.Seq] = c; Cmd n;
            while (!Closed && s.Waiting.TryGetValue(s.InRel + 1, out n))
            {
                if (n.Type != 8) { s.Waiting.Remove(n.Seq); s.InRel = n.Seq; host.Handle(this, n.Body, true, c.Ch); continue; }
                if (n.Start != n.Seq || n.Count < 1 || n.Count > 8192 || n.Total < 0 || n.Total > MaxMessage) { host.Drop(this, "fragmento inválido"); return; }
                for (int i = 0; i < n.Count; i++) if (!s.Waiting.ContainsKey(n.Start + i)) return;
                var all = new byte[n.Total];
                for (int i = 0; i < n.Count; i++)
                {
                    var f = s.Waiting[n.Start + i]; s.Waiting.Remove(n.Start + i);
                    if (f.Off < 0 || f.Off > all.Length - f.Body.Length) { host.Drop(this, "fragmento inválido"); return; }
                    Buffer.BlockCopy(f.Body, 0, all, f.Off, f.Body.Length);
                }
                s.InRel = n.Start + n.Count - 1; host.Handle(this, all, true, c.Ch);
            }
        }
        void Ack(Cmd c, int sent)
        { var w = new Buf(); w.U8(1); w.U8(c.Ch); w.U8(0); w.U8(4); w.I32(20); w.I32(c.Seq); w.I32(c.Seq); w.I32(sent); acks.Add(w.ToArray()); }
        void Acked(byte ch, int seq, int sentTime)
        {
            for (int i = 0; i < inFlight.Count; i++)
                if (inFlight[i].Ch == ch && inFlight[i].Seq == seq)
                {
                    int r = host.Now - sentTime; if (r >= 0 && r < 10000) rtt += (r - rtt) / 8;
                    if (closing && inFlight[i].Type == 4) Closed = true;
                    inFlight.RemoveAt(i); return;
                }
        }
        static int I(byte[] d, int p) { return (d[p] << 24) | (d[p + 1] << 16) | (d[p + 2] << 8) | d[p + 3]; }

        public void Tick()
        {
            int now = host.Now;
            if (now - LastRecv > 15000) { host.Drop(this, "sem resposta"); return; }
            if (closing && (Closed || now > closeAt)) { host.Drop(this, "desligado"); return; }
            Flush();
        }
        Buf pkt; int n;
        void Add(byte[] head, byte[] body)
        {
            int sz = head.Length + (body == null ? 0 : body.Length);
            if (pkt != null && (pkt.Len + sz > Mtu || n >= 60)) Out();
            if (pkt == null) { pkt = new Buf(); n = 0; pkt.I16(Id); pkt.U8(0); pkt.U8(0); pkt.I32(host.Now); pkt.I32(Challenge); }
            pkt.Put(head, 0, head.Length); if (body != null) pkt.Put(body, 0, body.Length); n++;
        }
        void Out() { if (pkt == null) return; var d = pkt.ToArray(); d[3] = (byte)n; pkt = null; host.Raw(d, Addr); }
        void Write(Cmd c)
        {
            int hdr = c.Type == 7 ? 16 : c.Type == 8 ? 32 : 12;
            var w = new Buf(); w.U8(c.Type); w.U8(c.Ch); w.U8(c.Flags); w.U8(4); w.I32(hdr + c.Body.Length); w.I32(c.Seq);
            if (c.Type == 7) w.I32(c.USeq);
            if (c.Type == 8) { w.I32(c.Start); w.I32(c.Count); w.I32(c.Num); w.I32(c.Total); w.I32(c.Off); }
            Add(w.ToArray(), c.Body);
        }
        public void Flush()
        {
            int now = host.Now;
            foreach (var a in acks) Add(a, null); acks.Clear();
            int budget = 32;
            foreach (var c in inFlight)
                if (now - c.LastSent > c.Rto && budget-- > 0) { c.LastSent = now; c.Rto = Math.Min(c.Rto * 2, 2000); c.Tries++; Write(c); }
            while (relOut.Count > 0 && inFlight.Count < Window && budget-- > 0)
            { var c = relOut.Dequeue(); c.LastSent = c.FirstSent = now; c.Rto = Math.Max(250, rtt * 2 + 100); inFlight.Add(c); Write(c); }
            while (unrelOut.Count > 0) Write(unrelOut.Dequeue());
            Out();
        }
    }

    public sealed class UdpHost
    {
        public readonly int Port; readonly Socket sock; readonly Thread th; volatile bool run = true;
        readonly Dictionary<string, Peer> peers = new Dictionary<string, Peer>();
        readonly Action<Peer, byte[], bool, byte> onMsg; readonly Action<Peer> onGone; short nextId = 1;
        static readonly System.Diagnostics.Stopwatch clock = System.Diagnostics.Stopwatch.StartNew();
        public int Now { get { return Clock; } }
        public static int Clock { get { return (int)clock.ElapsedMilliseconds + 10000; } }
        public Action OnTick;

        public UdpHost(IPAddress ip, int port, Action<Peer, byte[], bool, byte> msg, Action<Peer> gone)
        {
            Port = port; onMsg = msg; onGone = gone;
            sock = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
            try { sock.Bind(new IPEndPoint(ip, port)); } catch { sock.Close(); throw; }
            try { sock.ReceiveBufferSize = 1 << 20; sock.SendBufferSize = 1 << 20; } catch { }
            // Windows: não derrubar o socket quando um cliente some (WSAECONNRESET).
            try { sock.IOControl(-1744830452, new byte[4], null); } catch { }
            th = new Thread(Loop); th.IsBackground = true; th.Name = "photon-" + port; th.Start();
        }
        public void Stop() { run = false; th.Join(1000); try { sock.Close(); } catch { } }
        void Loop()
        {
            var buf = new byte[4096]; int last = 0;
            while (run)
            {
                try
                {
                    if (sock.Poll(5000, SelectMode.SelectRead))
                        for (int i = 0; i < 500 && sock.Available > 0; i++)
                        {
                            EndPoint from = new IPEndPoint(IPAddress.Any, 0); int len;
                            try { len = sock.ReceiveFrom(buf, ref from); } catch (SocketException) { continue; }
                            try { Packet(buf, len, from); } catch (Exception e) { Log.D("pacote ignorado de " + from + ": " + e.Message); }
                        }
                    int now = Now; if (now - last < 5) continue; last = now;
                    foreach (var p in new List<Peer>(peers.Values)) p.Tick();
                    if (OnTick != null) OnTick();
                }
                catch (Exception e) { Log.I("erro na porta " + Port + ": " + e.Message); Thread.Sleep(50); }
            }
            foreach (var p in peers.Values) { p.Kick(); p.Flush(); }
        }
        void Packet(byte[] d, int len, EndPoint from)
        {
            if (len == 13 && d[0] == 125) { Raw(Cut(d, len), from); return; } // teste de ping de região
            if (len < 24) return;
            int ch = (d[8] << 24) | (d[9] << 16) | (d[10] << 8) | d[11]; string key = from.ToString(); Peer p;
            bool have = peers.TryGetValue(key, out p); int first = d[2] == 204 ? 16 : 12;
            if (!have || p.Challenge != ch)
            {
                if (len < first + 12 || d[first] != 2 || peers.Count >= 500) return; // só aceita CONNECT
                if (have) Drop(p, "reconectou");
                p = new Peer(this, from, ch, nextId); nextId = (short)(nextId == 32000 ? 1 : nextId + 1);
                peers[key] = p; p.Verify(); Log.D(Port + ": conexão de " + key);
            }
            p.Receive(d, len);
        }
        static byte[] Cut(byte[] d, int n) { var r = new byte[n]; Buffer.BlockCopy(d, 0, r, 0, n); return r; }
        internal void Raw(byte[] d, EndPoint to) { try { sock.SendTo(d, to); } catch (SocketException) { } }
        internal void Handle(Peer p, byte[] m, bool rel, byte ch)
        { try { onMsg(p, m, rel, ch); } catch (Exception e) { Log.I("mensagem inválida: " + e.GetType().Name + " " + e.Message); } }
        internal void Drop(Peer p, string why)
        {
            Peer cur; string k = p.Addr.ToString(); if (peers.TryGetValue(k, out cur) && cur == p) peers.Remove(k);
            p.Closed = true; Log.D(Port + ": " + k + " " + why); if (p.State != null) { onGone(p); p.State = null; }
        }
    }
}
