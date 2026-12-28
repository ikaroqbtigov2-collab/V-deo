// Porta 5105: chat privado, convites, status dos amigos e conversa do clã.
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;

namespace PixelServer
{
    public sealed class ChatServer
    {
        readonly Store db; readonly TcpHost host; readonly Dictionary<string, Conn> on = new Dictionary<string, Conn>();
        sealed class Conn { public Stream S; public TcpClient C; public void Send(string l) { try { lock (this) TcpHost.Send(S, l); } catch { try { C.Close(); } catch { } } } }
        public ChatServer(Store d, IPAddress ip, int port) { db = d; host = new TcpHost(ip, port, Work); }
        public void Stop() { host.Stop(); }
        public int Online { get { lock (on) return on.Count; } }
        Conn Find(string id) { lock (on) { Conn c; return on.TryGetValue(id, out c) ? c : null; } }

        void Work(TcpClient c)
        {
            var s = c.GetStream(); var r = new LineReader(s, 64 * 1024); c.ReceiveTimeout = 20000;
            var hello = (r.Read() ?? "").Split('§'); string me = null; if (hello.Length < 4 || hello[0] != "1") return;
            List<string> mail = null;
            lock (db.Gate)
            {
                User u; if (!db.ByToken.TryGetValue(hello[3], out me) || me != hello[1] || !db.Users.TryGetValue(me, out u) || u.Banned) return;
                if (u.Mail.Count > 0) { mail = u.Mail; u.Mail = new List<string>(); db.Save(u); }
            }
            c.ReceiveTimeout = 0; try { c.Client.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.KeepAlive, true); } catch { }
            var conn = new Conn { S = s, C = c }; Conn old;
            lock (on) { on.TryGetValue(me, out old); on[me] = conn; } if (old != null) try { old.C.Close(); } catch { }
            try
            {
                conn.Send("0§^ok^"); if (mail != null) foreach (var m in mail) conn.Send(m);
                string line; while ((line = r.Read()) != null) { if (line.StartsWith("2§")) break; if (line.Length > 0) Route(me, line); }
            }
            finally
            {
                bool gone = false; lock (on) { Conn cur; if (on.TryGetValue(me, out cur) && cur == conn) { on.Remove(me); gone = true; } }
                if (gone) foreach (var f in Circle(me)) { var x = Find(f); if (x != null) x.Send(me + "§^7^¬0"); }
            }
        }
        // Amigos e colegas de clã: quem deve saber que o jogador saiu.
        HashSet<string> Circle(string me)
        {
            var h = new HashSet<string>();
            lock (db.Gate)
            {
                User u; if (!db.Users.TryGetValue(me, out u)) return h;
                foreach (var f in u.Follow) { User o; if (db.Users.TryGetValue(f, out o) && o.Follow.Contains(me)) h.Add(f); }
                Clan c; if (u.Clan != "" && db.Clans.TryGetValue(u.Clan, out c)) foreach (var m in c.Members) h.Add(m);
            }
            h.Remove(me); return h;
        }
        void Route(string me, string line)
        {
            int i = line.IndexOf('§'); if (i <= 0) return; string text = line.Substring(i + 1); if (text == "" || text.IndexOf('§') >= 0) return;
            if (text.StartsWith("^9^¬")) { int k = text.IndexOf('¬', 4); if (k < 0) return; text = "^9^¬" + text.Substring(k + 1); } // o jogo recebe sem o nome do clã
            string msg = me + "§" + text; bool keep = !text.StartsWith("^") || text.StartsWith("^1^") || text.StartsWith("^#^"); int n = 0;
            foreach (var to in new HashSet<string>(line.Substring(0, i).Split(',')))
            {
                if (to == "" || to == me || ++n > 120) continue;
                lock (db.Gate)
                {
                    User o; if (!db.Users.TryGetValue(to, out o) || o.Bot || o.Ban.Contains(me)) continue;
                    if (Find(to) == null) { if (keep && o.Mail.Count < 100 && !o.Mail.Contains(msg)) { o.Mail.Add(msg); db.Save(o); } continue; }
                }
                var c = Find(to); if (c != null) c.Send(msg);
            }
        }
    }
}
