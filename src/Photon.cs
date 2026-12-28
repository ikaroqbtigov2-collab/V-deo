// As três funções do Photon Cloud que o jogo usa: NameServer, Master e Game.
using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;

namespace PixelServer
{
    using Table = Dictionary<Raw, Raw>;
    using P = Dictionary<byte, Raw>;

    sealed class Sess
    {
        public string User; public bool Authed, InLobby; public Room Room; public int Actor;
        public Table Props = new Table(); public HashSet<byte> Groups = new HashSet<byte>();
        public Dictionary<string, Raw> Sent = new Dictionary<string, Raw>(); // salas já enviadas ao lobby
    }
    sealed class Cached { public int Actor; public byte Code; public Raw Data; }
    sealed class Room
    {
        public string Name; public Table Props = new Table(); public int NextActor = 1, Master; public bool Cleanup = true, PublishId, BroadcastAll;
        public SortedDictionary<int, Peer> Actors = new SortedDictionary<int, Peer>(); public List<Cached> Cache = new List<Cached>();
        public int EmptyTtl, EmptySince;
        public int Max { get { return PhotonServer.Get(Props, 255).AsInt(0); } }
        public bool Open { get { return PhotonServer.Get(Props, 253).AsBool(true); } }
        public bool Visible { get { return PhotonServer.Get(Props, 254).AsBool(true); } }
        public bool Full { get { return Max > 0 && Actors.Count >= Max; } }
    }

    public sealed class PhotonServer
    {
        const int Ok = 0, InvalidOp = -2, NotAllowed = -3, Exists = 32766, FullErr = 32765, ClosedErr = 32764, NoMatch = 32760, NotFound = 32758, BadAuth = 32767;
        const int MaxCache = 20000;
        readonly object gate = new object(); readonly int nsPort, masterPort, gamePort; readonly UdpHost ns, master, game;
        readonly Dictionary<string, Room> rooms = new Dictionary<string, Room>();
        readonly Dictionary<string, string> tokens = new Dictionary<string, string>();
        readonly HashSet<Peer> onMaster = new HashSet<Peer>(); int lastLobby;
        /// Endereço público opcional; sem ele, usa o endereço local por onde o cliente chegou.
        public string PublicAddress;

        public PhotonServer(IPAddress ip, int masterPort, int gamePort, int nsPort)
        {
            this.masterPort = masterPort; this.gamePort = gamePort; this.nsPort = nsPort;
            try
            {
                ns = new UdpHost(ip, nsPort, (p, m, r, c) => On(0, p, m, r, c), p => { });
                master = new UdpHost(ip, masterPort, (p, m, r, c) => On(1, p, m, r, c), p => { lock (gate) onMaster.Remove(p); });
                game = new UdpHost(ip, gamePort, (p, m, r, c) => On(2, p, m, r, c), p => { lock (gate) Leave(p); });
            }
            catch { Stop(); throw; }
            master.OnTick = LobbyTick; game.OnTick = SweepRooms;
        }
        public void Stop() { if (ns != null) ns.Stop(); if (master != null) master.Stop(); if (game != null) game.Stop(); }
        public string Stats() { lock (gate) { int n = 0; foreach (var r in rooms.Values) n += r.Actors.Count; return rooms.Count + " sala(s), " + n + " em partida"; } }

        internal static Raw Get(Table t, byte k) { Raw v; return t.TryGetValue(Raw.Byte(k), out v) ? v : Raw.Null; }
        static Raw Get(P p, byte k) { Raw v; return p.TryGetValue(k, out v) ? v : Raw.Null; }
        static void Reply(Peer p, byte op, int code, string msg, P pr, bool enc) { p.Send(Msg.Response(3, op, code, msg, pr, enc ? p.Crypto : null), true, 0); }
        static void Event(Peer p, byte code, P pr) { p.Send(Msg.Event(code, pr), true, 0); }

        string AddrFor(Peer p, int port)
        {
            if (!string.IsNullOrEmpty(PublicAddress)) return PublicAddress + ":" + port;
            try
            {
                using (var s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp))
                { s.Connect(p.Addr); return ((IPEndPoint)s.LocalEndPoint).Address + ":" + port; }
            }
            catch { return "127.0.0.1:" + port; }
        }

        void On(int role, Peer p, byte[] m, bool rel, byte ch)
        {
            if (m.Length >= 5 && m[0] == 'P' && m[1] == 'O' && m[2] == 'S' && m[3] == 'T') { Init(p); return; }
            if (m.Length < 2 || m[0] != 243) return;
            int type = m[1] & 0x7f; bool enc = (m[1] & 0x80) != 0;
            if (type == 0) { Init(p); return; }
            var s = p.State as Sess; if (s == null) return;
            byte[] body; int at;
            if (enc) { if (p.Crypto == null) return; body = p.Crypto.Decrypt(m, 2, m.Length - 2); at = 0; } else { body = m; at = 2; }
            var r = new Rd(body, at); byte op = (byte)r.U8(); var pr = r.Params();
            if (type == 6)
            {
                if (op != 0) return;
                var c = new Crypto(Get(pr, 1).AsBytes()); p.Send(Msg.Response(7, 0, 0, null, new P { { 1, Raw.Bytes(c.PublicKey) } }, null), true, 0); p.Crypto = c; return;
            }
            if (type != 2) return;
            lock (gate)
            {
                if (op == 230 || op == 231) { Auth(role, p, s, op, pr, enc); return; }
                if (role == 0) { NameServer(p, op, enc); return; }
                if (!s.Authed) { Reply(p, op, NotAllowed, "sem autenticação", null, enc); return; }
                if (role == 1) Master(p, s, op, pr, enc); else Game(p, s, op, pr, rel, ch, enc);
            }
        }
        static void Init(Peer p) { if (p.State == null) { p.State = new Sess(); p.Send(new byte[] { 243, 1, 0 }, true, 0); } }

        void Auth(int role, Peer p, Sess s, byte op, P pr, bool enc)
        {
            string tok = Get(pr, 221).AsStr(), user = null;
            if (tok != null) tokens.TryGetValue(tok, out user);
            if (user == null)
            {
                if (role == 2) { Reply(p, op, BadAuth, "token inválido", null, enc); return; }
                user = Get(pr, 225).AsStr(); if (string.IsNullOrEmpty(user)) user = Guid.NewGuid().ToString();
                var b = new byte[16]; new RNGCryptoServiceProvider().GetBytes(b); tok = Convert.ToBase64String(b);
                if (tokens.Count > 20000) tokens.Clear();
                tokens[tok] = user;
            }
            s.User = user; s.Authed = true;
            var o = new P { { 221, Raw.Str(tok) } };
            if (role != 2) o[225] = Raw.Str(user);
            if (role == 0) o[230] = Raw.Str(AddrFor(p, masterPort));
            Reply(p, op, Ok, null, o, enc);
            if (role == 1) { onMaster.Add(p); Stats(p); }
        }
        void NameServer(Peer p, byte op, bool enc)
        {
            if (op == 220) Reply(p, op, Ok, null, new P { { 210, Raw.Strs(new[] { "eu" }) }, { 230, Raw.Strs(new[] { AddrFor(p, masterPort) }) } }, enc);
            else Reply(p, op, InvalidOp, "operação desconhecida", null, enc);
        }
        void Stats(Peer p)
        {
            int n = 0; foreach (var r in rooms.Values) n += r.Actors.Count;
            Event(p, 226, new P { { 229, Raw.Int(n) }, { 227, Raw.Int(onMaster.Count) }, { 228, Raw.Int(rooms.Count) } });
        }

        // ---------- Master: lobby e escolha de sala ----------
        void Master(Peer p, Sess s, byte op, P pr, bool enc)
        {
            string name = Get(pr, 255).AsStr(); Room r;
            switch (op)
            {
                case 229:
                    s.InLobby = true; s.Sent.Clear(); Reply(p, op, Ok, null, null, enc);
                    Event(p, 230, new P { { 222, Raw.Table(LobbyDiff(s)) } }); return;
                case 228: s.InLobby = false; Reply(p, op, Ok, null, null, enc); return;
                case 227:
                    if (string.IsNullOrEmpty(name)) name = Guid.NewGuid().ToString();
                    if (rooms.TryGetValue(name, out r) && r.Actors.Count > 0) { Reply(p, op, Exists, "A sala já existe", null, enc); return; }
                    GoTo(p, op, name, enc); return;
                case 226:
                    if (string.IsNullOrEmpty(name)) { Reply(p, op, NotFound, "Sala não encontrada", null, enc); return; }
                    if (!rooms.TryGetValue(name, out r)) { if (Get(pr, 215).AsInt(0) != 1) { Reply(p, op, NotFound, "Sala não encontrada", null, enc); return; } }
                    else if (!r.Open) { Reply(p, op, ClosedErr, "Sala fechada", null, enc); return; }
                    else if (r.Full) { Reply(p, op, FullErr, "Sala cheia", null, enc); return; }
                    GoTo(p, op, name, enc); return;
                case 225:
                {
                    var want = Get(pr, 248).AsTable(); Room best = null;
                    foreach (var x in rooms.Values)
                    {
                        if (!x.Open || !x.Visible || x.Full || x.Actors.Count == 0) continue;
                        bool ok = true;
                        foreach (var kv in want) { Raw v; if (!x.Props.TryGetValue(kv.Key, out v) || !v.Equals(kv.Value)) { ok = false; break; } }
                        if (ok && (best == null || x.Actors.Count > best.Actors.Count)) best = x;
                    }
                    if (best == null) Reply(p, op, NoMatch, "Nenhuma sala aberta", null, enc); else GoTo(p, op, best.Name, enc);
                    return;
                }
                case 222:
                {
                    var ids = Get(pr, 1).AsStrs(); var on = new bool[ids.Count]; var where = new string[ids.Count];
                    for (int i = 0; i < ids.Count; i++)
                    {
                        where[i] = "";
                        foreach (var q in onMaster) if (((Sess)q.State).User == ids[i]) on[i] = true;
                        foreach (var x in rooms.Values) foreach (var a in x.Actors.Values) if (((Sess)a.State).User == ids[i]) { on[i] = true; where[i] = x.Name; }
                    }
                    Reply(p, op, Ok, null, new P { { 1, Raw.Bools(on) }, { 2, Raw.Strs(where) } }, enc); return;
                }
                case 218: Reply(p, op, Ok, null, null, enc); return;
                default: Reply(p, op, InvalidOp, "operação desconhecida", null, enc); return;
            }
        }
        void GoTo(Peer p, byte op, string room, bool enc)
        { Reply(p, op, Ok, null, new P { { 255, Raw.Str(room) }, { 230, Raw.Str(AddrFor(p, gamePort)) } }, enc); }

        Raw Listing(Room r)
        {
            var t = new Table(); t[Raw.Byte(253)] = Raw.Bool(r.Open); t[Raw.Byte(255)] = Raw.Byte((byte)r.Max); t[Raw.Byte(252)] = Raw.Byte((byte)r.Actors.Count);
            foreach (var k in Get(r.Props, 250).AsStrs()) { Raw v, key = Raw.Str(k); if (r.Props.TryGetValue(key, out v)) t[key] = v; }
            return Raw.Table(t);
        }
        Table LobbyDiff(Sess s)
        {
            var d = new Table(); var seen = new HashSet<string>();
            foreach (var r in rooms.Values)
            {
                if (!r.Visible || r.Actors.Count == 0) continue; seen.Add(r.Name);
                var l = Listing(r); Raw old; if (s.Sent.TryGetValue(r.Name, out old) && old.Equals(l)) continue;
                s.Sent[r.Name] = l; d[Raw.Str(r.Name)] = l;
            }
            foreach (var n in new List<string>(s.Sent.Keys))
                if (!seen.Contains(n)) { s.Sent.Remove(n); d[Raw.Str(n)] = Raw.Table(new Table { { Raw.Byte(251), Raw.Bool(true) } }); }
            return d;
        }
        void LobbyTick()
        {
            int now = UdpHost.Clock; if (now - lastLobby < 1000) return; lastLobby = now;
            lock (gate) foreach (var p in onMaster)
            { var s = p.State as Sess; if (s == null || !s.InLobby) continue; var d = LobbyDiff(s); if (d.Count > 0) Event(p, 229, new P { { 222, Raw.Table(d) } }); }
        }

        // ---------- Game: a sala em si ----------
        void Game(Peer p, Sess s, byte op, P pr, bool rel, byte ch, bool enc)
        {
            switch (op)
            {
                case 227: case 226: Enter(p, s, op, pr, enc); return;
                case 254: Reply(p, op, Ok, null, null, enc); Leave(p); return;
            }
            var r = s.Room; if (r == null) { Reply(p, op, NotAllowed, "fora de uma sala", null, enc); return; }
            switch (op)
            {
                case 253: Raise(p, s, r, pr, rel, ch); return;
                case 252: SetProps(p, s, r, pr, enc); return;
                case 251: Reply(p, op, Ok, null, new P { { 249, ActorProps(r, 0) }, { 248, Raw.Table(r.Props) } }, enc); return;
                case 248:
                {
                    if (pr.ContainsKey(239)) { var b = Get(pr, 239).AsBytes(); if (b != null) { if (b.Length == 0) s.Groups.Clear(); else foreach (var g in b) s.Groups.Remove(g); } }
                    if (pr.ContainsKey(238)) { var b = Get(pr, 238).AsBytes(); if (b != null) { if (b.Length == 0) for (int g = 1; g < 256; g++) s.Groups.Add((byte)g); else foreach (var g in b) s.Groups.Add(g); } }
                    return;
                }
                default: Reply(p, op, InvalidOp, "operação desconhecida", null, enc); return;
            }
        }
        void Enter(Peer p, Sess s, byte op, P pr, bool enc)
        {
            if (s.Room != null) { Reply(p, op, NotAllowed, "já está numa sala", null, enc); return; }
            string name = Get(pr, 255).AsStr(); Room r;
            if (string.IsNullOrEmpty(name)) { Reply(p, op, InvalidOp, "sala sem nome", null, enc); return; }
            bool have = rooms.TryGetValue(name, out r);
            if (op == 227 && have && r.Actors.Count > 0) { Reply(p, op, Exists, "A sala já existe", null, enc); return; }
            if (op == 226 && !have && Get(pr, 215).AsInt(0) != 1) { Reply(p, op, NotFound, "Sala não encontrada", null, enc); return; }
            if (op == 226 && have && !r.Open) { Reply(p, op, ClosedErr, "Sala fechada", null, enc); return; }
            if (op == 226 && have && r.Full) { Reply(p, op, FullErr, "Sala cheia", null, enc); return; }
            if (!have || op == 227)
            {
                r = new Room { Name = name, Props = Get(pr, 248).AsTable() }; int f = Get(pr, 191).AsInt(0);
                r.Cleanup = Get(pr, 241).AsBool((f & 2) != 0); r.PublishId = Get(pr, 239).AsBool((f & 8) != 0); r.BroadcastAll = (f & 32) != 0;
                r.EmptyTtl = Math.Min(Get(pr, 236).AsInt(0), 300000); rooms[name] = r;
                Log.I("Sala criada: " + name);
            }
            int nr = r.NextActor++; s.Actor = nr; s.Room = r; s.Props = Get(pr, 249).AsTable();
            if (r.PublishId) s.Props[Raw.Byte(253)] = Raw.Str(s.User);
            r.Actors[nr] = p; if (r.Actors.Count == 1) SetMaster(r, nr);
            var list = Raw.Ints(new List<int>(r.Actors.Keys));
            Reply(p, op, Ok, null, new P { { 254, Raw.Int(nr) }, { 252, list }, { 249, ActorProps(r, nr) }, { 248, Raw.Table(r.Props) } }, enc);
            var ev = Msg.Event(255, new P { { 254, Raw.Int(nr) }, { 252, list }, { 249, Raw.Table(s.Props) } });
            foreach (var a in r.Actors.Values) a.Send(ev, true, 0);
            foreach (var c in r.Cache) Event(p, c.Code, Ev(c.Actor, c.Data));
        }
        static void SetMaster(Room r, int nr) { r.Master = nr; r.Props[Raw.Byte(248)] = Raw.Int(nr); }
        static P Ev(int from, Raw data) { var o = new P { { 254, Raw.Int(from) } }; if (data != null) o[245] = data; return o; }
        static Raw ActorProps(Room r, int except)
        { var t = new Table(); foreach (var a in r.Actors) if (a.Key != except) t[Raw.Int(a.Key)] = Raw.Table(((Sess)a.Value.State).Props); return Raw.Table(t); }

        void Leave(Peer p)
        {
            var s = p.State as Sess; if (s == null || s.Room == null) return;
            var r = s.Room; int nr = s.Actor; s.Room = null; r.Actors.Remove(nr);
            if (r.Cleanup) r.Cache.RemoveAll(c => c.Actor == nr);
            if (r.Actors.Count == 0)
            { r.EmptySince = UdpHost.Clock; if (r.EmptyTtl <= 0) { rooms.Remove(r.Name); Log.I("Sala encerrada: " + r.Name); } return; }
            var ev = new P { { 254, Raw.Int(nr) }, { 252, Raw.Ints(new List<int>(r.Actors.Keys)) } };
            // Só avisa quando o anfitrião mudou de verdade: o cliente trata a presença do campo como troca.
            if (r.Master == nr) { foreach (var k in r.Actors.Keys) { SetMaster(r, k); break; } ev[203] = Raw.Int(r.Master); }
            foreach (var a in r.Actors.Values) Event(a, 254, ev);
        }
        void SweepRooms()
        {
            lock (gate)
            {
                List<string> dead = null; int now = UdpHost.Clock;
                foreach (var r in rooms.Values) if (r.Actors.Count == 0 && now - r.EmptySince > r.EmptyTtl) (dead ?? (dead = new List<string>())).Add(r.Name);
                if (dead != null) foreach (var n in dead) { rooms.Remove(n); Log.I("Sala encerrada: " + n); }
            }
        }
        void SetProps(Peer p, Sess s, Room r, P pr, bool enc)
        {
            var props = Get(pr, 251).AsTable(); int target = Get(pr, 254).AsInt(0); Table dst; Peer q = null;
            if (target > 0 && !r.Actors.TryGetValue(target, out q)) { Reply(p, 252, InvalidOp, "jogador não encontrado", null, enc); return; }
            dst = target > 0 ? ((Sess)q.State).Props : r.Props;
            bool cas = pr.ContainsKey(231);
            if (cas) foreach (var kv in Get(pr, 231).AsTable())
            { Raw v; if (!dst.TryGetValue(kv.Key, out v)) v = Raw.Null; if (!v.Equals(kv.Value)) { Reply(p, 252, InvalidOp, "CAS: valor mudou", null, enc); return; } }
            if (target <= 0)
            {
                Raw m; if (props.TryGetValue(Raw.Byte(248), out m))
                { int nm = m.AsInt(0); if (!r.Actors.ContainsKey(nm)) { Reply(p, 252, InvalidOp, "novo anfitrião não está na sala", null, enc); return; } r.Master = nm; }
            }
            foreach (var kv in props) dst[kv.Key] = kv.Value;
            Reply(p, 252, Ok, null, null, enc);
            if (!Get(pr, 250).AsBool(false)) return;
            var ev = Msg.Event(253, new P { { 254, Raw.Int(s.Actor) }, { 253, Raw.Int(target) }, { 251, Raw.Table(props) } });
            foreach (var a in r.Actors.Values) if (a != p || cas || r.BroadcastAll) a.Send(ev, true, 0);
        }
        void Raise(Peer p, Sess s, Room r, P pr, bool rel, byte ch)
        {
            byte code = (byte)Get(pr, 244).AsInt(0); Raw data; pr.TryGetValue(245, out data);
            int cache = Get(pr, 247).AsInt(0), group = Get(pr, 240).AsInt(0), recv = Get(pr, 246).AsInt(0);
            List<int> targets = pr.ContainsKey(252) ? Get(pr, 252).AsInts() : null;
            if (cache == 6)
            {
                var f = data == null ? new Table() : data.AsTable();
                r.Cache.RemoveAll(c => (code == 0 || c.Code == code) && (targets == null || targets.Contains(c.Actor)) && Match(c.Data, f)); return;
            }
            if (cache == 7) { r.Cache.RemoveAll(c => c.Actor != 0 && !r.Actors.ContainsKey(c.Actor)); return; }
            if (cache == 4 || cache == 5)
            {
                if (r.Cache.Count >= MaxCache) r.Cache.RemoveAt(0);
                r.Cache.Add(new Cached { Actor = cache == 5 ? 0 : s.Actor, Code = code, Data = data });
            }
            var ev = Msg.Event(code, Ev(s.Actor, data));
            foreach (var a in r.Actors)
            {
                bool ok;
                if (targets != null) ok = targets.Contains(a.Key);
                else if (group != 0) ok = a.Value != p && ((Sess)a.Value.State).Groups.Contains((byte)group);
                else ok = recv == 1 || (recv == 2 ? a.Key == r.Master : a.Value != p);
                if (ok) a.Value.Send(ev, rel, ch);
            }
        }
        static bool Match(Raw data, Table filter)
        {
            if (filter.Count == 0) return true; if (data == null) return false; var t = data.AsTable();
            foreach (var kv in filter) { Raw v; if (!t.TryGetValue(kv.Key, out v) || !v.Equals(kv.Value)) return false; }
            return true;
        }
    }
}
