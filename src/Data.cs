// Porta 5115: contas, desenhos, galeria, clãs, amigos e placar.
// Pedido: "código|argumentos;separados;assim|token". Resposta: uma linha. "$0$" = erro, "$3$" = sem login.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Net;
using System.Net.Sockets;
using System.Text;

namespace PixelServer
{
    public sealed class DataServer
    {
        const string Err = "$0$;", NoAuth = "$3$", Ok = "1"; const int MaxFriends = 50, Infinite = 999999, MaxSkin = 3500000, MaxClan = 52;
        readonly Store db; readonly TcpHost host; readonly Func<int> online; public bool Cheats = true;
        public DataServer(Store d, IPAddress ip, int port, Func<int> on) { db = d; online = on; host = new TcpHost(ip, port, Work); }
        public void Stop() { host.Stop(); }

        void Work(TcpClient c)
        {
            c.ReceiveTimeout = 15000; var s = c.GetStream(); var r = new LineReader(s, 6 * 1024 * 1024); string line = r.Read(); if (line == null) return;
            string a; try { a = Handle(line); } catch (Exception e) { Log.I("pedido com erro (" + line.Substring(0, Math.Min(5, line.Length)) + "): " + e.Message); a = Err; }
            TcpHost.Send(s, a); try { r.Read(); } catch { } // o jogo confirma com "+"
        }
        static int Int(string s) { int v; return int.TryParse(s, NumberStyles.Integer, CultureInfo.InvariantCulture, out v) ? v : 0; }
        static string At(string[] a, int i) { return i < a.Length ? a[i] : ""; }
        static int Add(int a, int b) { long r = (long)a + b; return r < 0 ? 0 : r > 2000000000 ? 2000000000 : (int)r; }
        static long Unix() { return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds; }

        public string Handle(string line)
        {
            int i = line.IndexOf('|'), j = line.LastIndexOf('|'); if (i < 1 || j <= i) return Err;
            string op = line.Substring(0, i), arg = line.Substring(i + 1, j - i - 1), tok = line.Substring(j + 1); var a = arg.Split(';');
            Log.D("dados: " + op);
            // Hash de senha é lento de propósito; fica fora da trava.
            if (op == "eb1y0") return Login(a);
            if (op == "fgret") return ChangeLogin(a, tok);
            lock (db.Gate)
            {
                string id; User me; if (!db.ByToken.TryGetValue(tok, out id) || !db.Users.TryGetValue(id, out me) || me.Banned) return NoAuth;
                return Run(op, arg, a, me);
            }
        }
        User U(string id) { User u; return db.Users.TryGetValue(id, out u) ? u : null; }

        string Login(string[] a)
        {
            string reg = At(a, 0), name = At(a, 1).ToLowerInvariant(), pass = At(a, 2), google = At(a, 4), pref = At(a, 5); User u = null;
            if (name != "")
            {
                string salt, hash; lock (db.Gate) { foreach (var x in db.Users.Values) if (x.Login == name) { u = x; break; } if (u == null) return "$0$;3"; salt = u.PassSalt; hash = u.PassHash; }
                if (Store.Hash(salt, pass) != hash) return "$0$;3";
                lock (db.Gate) return Enter(u);
            }
            lock (db.Gate)
            {
                if (google != "") foreach (var x in db.Users.Values) if (x.Google == google) { u = x; break; }
                if (u == null && reg != "") foreach (var x in db.Users.Values) if (x.Reg == reg) { u = x; break; }
                if (u == null) { if (reg == "" && google == "") return Err; u = db.Create(pref); u.Reg = reg; Log.I("Jogador novo: " + u.Name + " (" + u.Id + ")"); }
                if (google != "" && u.Google == "") u.Google = google;
                return Enter(u);
            }
        }
        string Enter(User u)
        {
            if (u.Banned) return "$0$;2"; u.LastLogin = DateTime.Now.ToString("yyyy-MM-dd"); db.Save(u); Log.I("Entrou: " + u.Name);
            // O 4º campo é o token; o jogo o retira antes de ler o resto.
            return u.Id + ";" + u.Name + ";0;" + u.Token + ";" + u.Login + ";" + (u.Login == "" ? "" : "******");
        }
        string ChangeLogin(string[] a, string tok)
        {
            string login = Store.Clean(At(a, 0), 13).ToLowerInvariant(), pass = At(a, 1), secret = At(a, 2); if (login.Length < 3 || pass.Length < 4 || secret == "") return "$0$;1";
            string salt = db.RandomHex(8), h = Store.Hash(salt, pass), id, sh; User me;
            lock (db.Gate) { if (!db.ByToken.TryGetValue(tok, out id) || (me = U(id)) == null) return NoAuth; sh = me.SecretHash; }
            string s = Store.Hash(id, secret); if (sh != "" && sh != s) return "$0$;2";
            lock (db.Gate)
            {
                foreach (var x in db.Users.Values) if (x != me && x.Login == login) return "$0$;1";
                me.Login = login; me.PassSalt = salt; me.PassHash = h; me.SecretHash = s; db.Save(me); return Ok;
            }
        }

        bool Fr(User a, User b) { return a.Follow.Contains(b.Id) && b.Follow.Contains(a.Id); }
        List<User> Friends(User u) { var l = new List<User>(); foreach (var f in u.Follow) { var o = U(f); if (o != null && Fr(u, o)) l.Add(o); } return l; }
        List<User> Followers(User u) { var l = new List<User>(); foreach (var o in db.Users.Values) if (o.Follow.Contains(u.Id) && !u.Follow.Contains(o.Id)) l.Add(o); return l; }
        List<User> Following(User u) { var l = new List<User>(); foreach (var f in u.Follow) { var o = U(f); if (o != null && !Fr(u, o)) l.Add(o); } return l; }
        static string Names(IEnumerable<User> l) { var b = new StringBuilder(); foreach (var u in l) b.Append(u.Id).Append(':').Append(u.Name).Append(',').Append(u.Clan).Append('|'); return b.Length == 0 ? Err : b.ToString(); }
        static string Range(List<User> l, int from, int to) { from = Math.Max(0, from); if (from >= l.Count || to < from) return Err; to = Math.Min(to, l.Count - 1); var b = new StringBuilder(); for (int i = from; i <= to; i++) b.Append(l[i].Id).Append(':').Append(l[i].Name).Append('|'); return b.ToString(); }

        List<Pic> Of(string owner) { var l = new List<Pic>(); foreach (var p in db.Pics.Values) if (p.Owner == owner) l.Add(p); return l; }
        List<Pic> Gallery(string sort)
        {
            var l = new List<Pic>(); foreach (var p in db.Pics.Values) if (p.Public) l.Add(p); long now = Unix();
            Func<Pic, double> hot = p => (p.Likes + 1) / Math.Pow((now - p.PublicAt) / 86400.0 + 2, 1.2);
            if (sort == "top") l.Sort((x, y) => x.Likes != y.Likes ? y.Likes.CompareTo(x.Likes) : y.Id.CompareTo(x.Id));
            else if (sort == "pop") l.Sort((x, y) => { int c = hot(y).CompareTo(hot(x)); return c != 0 ? c : y.Id.CompareTo(x.Id); });
            else l.Sort((x, y) => x.PublicAt != y.PublicAt ? y.PublicAt.CompareTo(x.PublicAt) : y.Id.CompareTo(x.Id));
            return l;
        }
        string Show(Pic p, User me, bool only)
        {
            string data = Convert.ToBase64String(db.Image(p)); if (only) return data; var o = U(p.Owner);
            return string.Join("|", new[] { "1", p.Likes.ToString(), p.Id.ToString(), p.LikedBy.Contains(me.Id) || p.Owner == me.Id ? "false" : "true", p.Owner, p.Public ? "true" : "false", o == null ? "?" : o.Name, p.Theme, p.Date, data, "pixel_" + p.Id });
        }
        Pic Pic(string id) { Pic p; return db.Pics.TryGetValue(Int(id), out p) ? p : null; }
        Clan ClanOf(string n) { Clan c; return n != "" && db.Clans.TryGetValue(n, out c) ? c : null; }
        int Rating(Clan c) { int n = 0; foreach (var m in c.Members) { var u = U(m); if (u != null) n = Add(n, u.Likes); } return n; }
        void LeaveClan(User u)
        {
            var c = ClanOf(u.Clan); u.Clan = ""; db.Save(u); if (c == null) return; c.Members.Remove(u.Id);
            if (c.Owner == u.Id || c.Members.Count == 0) { foreach (var m in c.Members) { var o = U(m); if (o != null) { o.Clan = ""; db.Save(o); } } db.Delete(c); } else db.Save(c);
        }

        string Run(string op, string arg, string[] a, User me)
        {
            User o; Pic p; Clan c; List<Pic> l; int n;
            switch (op)
            {
                case "8xl4i": // dados do jogador
                {
                    if ((o = U(At(a, 0))) == null) return Err;
                    int rel = o == me ? 0 : me.Ban.Contains(o.Id) ? 4 : o.Ban.Contains(me.Id) ? 5 : Fr(me, o) ? 3 : o.Follow.Contains(me.Id) ? 2 : me.Follow.Contains(o.Id) ? 1 : 0;
                    return string.Join("|", new[] { o.Name, o.LastLogin, (o.Rich ? Infinite : o.Diamonds).ToString(), o.Likes.ToString(), o.Created, o.Clan, o.Info, Followers(o).Count.ToString(), Following(o).Count.ToString(), rel.ToString() });
                }
                case "788sw": n = Int(At(a, 0)); if (n > 0 || !me.Rich) me.Diamonds = Add(me.Diamonds, n); me.Likes = Add(me.Likes, Int(At(a, 1))); db.Save(me); return Ok;
                case "imwin": // vitória: sequência dentro de 12 h multiplica o prêmio
                {
                    long now = Unix(); me.Streak = now - me.LastWin < 43200 ? me.Streak + 1 : 1; me.LastWin = now; me.Wins++;
                    double mul = Math.Min(2.0, 1 + 0.1 * (me.Streak - 1)); int li = (int)(Math.Max(0, Math.Min(100000, Int(At(a, 0)))) * mul), di = (int)(Math.Max(0, Math.Min(100000, Int(At(a, 1)))) * mul), bonus = me.Streak % 5 == 0 ? 50 : 0;
                    me.Likes = Add(me.Likes, li); me.Diamonds = Add(me.Diamonds, di + bonus); db.Save(me);
                    return (mul > 1 ? mul.ToString("0.0", CultureInfo.InvariantCulture) : "") + ";" + li + ";" + di + ";" + bonus;
                }
                case "x12yg": // nome ou informações
                {
                    int k = arg.IndexOf(';'); if (k < 0) return Err; string v = arg.Substring(k + 1);
                    if (a[0] == "3") { v = Store.Clean(v, 13); if (v == "" || ((o = db.ByName(v)) != null && o != me)) return Err; me.Name = v; }
                    else if (a[0] == "4") me.Info = v.Replace("|", "").Substring(0, Math.Min(600, v.Replace("|", "").Length)); else return Err;
                    db.Save(me); return Ok;
                }
                case "57n1t":
                {
                    var us = new List<User>(); foreach (var u in db.Users.Values) if (!u.Bot && !u.Banned) us.Add(u); us.Sort((x, y) => y.Likes.CompareTo(x.Likes));
                    var b = new StringBuilder(); for (n = 0; n < us.Count && n < Math.Max(1, Math.Min(100, Int(At(a, 0)))); n++) b.Append(us[n].Id).Append(';').Append(us[n].Name).Append(';').Append(us[n].Likes).Append('|'); return b.Length == 0 ? Err : b.ToString();
                }
                case "gtonl": return Math.Max(1, online()).ToString();
                case "xcvsa": return (o = U(At(a, 0))) == null ? Err : o.Items;
                case "xcvss": { int k = arg.IndexOf(';'); if (k < 0) return Err; me.Items = arg.Substring(k + 1).Replace("|", ""); if (me.Items.Length > 4000) me.Items = me.Items.Substring(0, 4000); db.Save(me); return Ok; }
                case "jjaw2": o = db.ByName(arg.Trim()); return o == null || o.Bot ? Err : o.Id;
                case "ghtaa": // like em outro jogador
                    if ((o = U(At(a, 0))) == null || o == me) return Err; o.Likes = Add(o.Likes, At(a, 1) == "+1" ? 1 : -1); db.Save(o); return Ok;

                // ----- desenhos -----
                case "c059o":
                {
                    if (a.Length < 5) return Err; byte[] png; try { png = Convert.FromBase64String(a[4]); } catch (FormatException) { return Err; }
                    if (png.Length < 24 || png.Length > 1500000 || png[0] != 137 || png[1] != 80 || png[2] != 78 || png[3] != 71 || Of(me.Id).Count >= 500) return Err;
                    p = db.AddPic(me, Int(a[0]).ToString(), Store.Clean(a[2], 20), Math.Max(0, Math.Min(100000, Int(a[3]))), png); return p.Id.ToString();
                }
                case "05c9o": return (At(a, 0) == "gallery" ? Gallery("id") : Of(At(a, 0))).Count.ToString();
                case "99x4y":
                    if (At(a, 2) != "null" && At(a, 2) != "") { p = Pic(At(a, 2)); return p == null || p.Owner != At(a, 0) ? Err : Show(p, me, At(a, 3) == "1"); }
                    l = Of(At(a, 0)); n = Int(At(a, 1)); return n < 0 || n >= l.Count ? Err : Show(l[n], me, At(a, 3) == "1");
                case "iuq14": // o jogo sempre supõe 1000 desenhos, então a lista dá a volta
                    l = Gallery(At(a, 1)); if (l.Count == 0) return Err; return Show(l[Math.Abs(Int(At(a, 0)) % l.Count)], me, At(a, 2) == "1");
                case "x99ym":
                    if ((p = Pic(At(a, 1))) == null || p.Owner == me.Id) return Err; o = U(p.Owner);
                    if (p.LikedBy.Remove(me.Id)) { if (o != null) o.Likes = Add(o.Likes, -1); } else { p.LikedBy.Add(me.Id); if (o != null) o.Likes = Add(o.Likes, 1); }
                    db.Save(p); if (o != null) db.Save(o); return Ok;
                case "g19ag": if ((p = Pic(At(a, 0))) == null || p.Owner != me.Id) return Err; db.Delete(p); return Ok;
                case "n39ga":
                {
                    if ((p = Pic(At(a, 0))) == null || p.Owner != me.Id) return Err; if (p.Public) return Ok;
                    int cost = Math.Max(50, p.Likes); if (!me.Rich) { if (me.Diamonds < cost) return Err; me.Diamonds -= cost; } p.Public = true; p.PublicAt = Unix(); db.Save(me); db.Save(p); return Ok;
                }
                case "l2uyt": if ((p = Pic(At(a, 0))) == null || p.Owner != me.Id) return Err; p.Public = false; db.Save(p); return Ok;

                // ----- extras do menu debug -----
                case "dbinf": if (!Cheats) return Err; me.Rich = arg == "1"; db.Save(me); return Ok;
                case "dbadd": if (!Cheats) return Err; me.Diamonds = Add(me.Diamonds, Math.Max(0, Math.Min(1000000, Int(arg)))); db.Save(me); return Ok;
                case "skput":
                {
                    byte[] d; try { d = Convert.FromBase64String(arg); } catch (FormatException) { return Err; }
                    if (d.Length < 32 || d.Length > MaxSkin || d[0] != 'P' || d[1] != 'X' || d[2] != 'M' || d[3] != '1' && d[3] != '2') return Err; db.SetSkin(me, d); return me.Skin;
                }
                case "skdel": db.SetSkin(me, null); return Ok;
                case "skids": // "id,id,..." -> "id:hash,id:hash,"
                {
                    var b = new StringBuilder("="); n = 0; foreach (var x in arg.Split(',')) if (++n <= 64 && (o = U(x)) != null) b.Append(o.Id).Append(':').Append(o.Skin).Append(','); return b.ToString();
                }
                case "skget": { var d = db.Skin(arg); return d == null ? Err : Convert.ToBase64String(d); }

                // ----- clãs -----
                case "ygq12": return ClanOf(arg) != null ? "1" : "0";
                case "ywe22":
                {
                    string name = Store.Clean(At(a, 0), 10); if (name == "" || me.Clan != "" || ClanOf(name) != null) return Err;
                    c = new Clan { Name = name, Owner = me.Id }; c.Members.Add(me.Id); db.Clans[name] = c; me.Clan = name; db.Save(c); db.Save(me); return Ok;
                }
                case "vve28": // o "segredo" do convite é o número do dono
                    if ((c = ClanOf(At(a, 0))) == null || c.Owner != At(a, 1) || c.Members.Count >= MaxClan) return Err; if (c.Members.Contains(me.Id)) return Ok;
                    if (me.Clan != "") LeaveClan(me); c.Members.Add(me.Id); me.Clan = c.Name; db.Save(c); db.Save(me); return Ok;
                case "pow94": if (me.Clan != "") LeaveClan(me); return Ok;
                case "iipot": if ((c = ClanOf(At(a, 1))) == null || c.Owner != me.Id || (o = U(At(a, 0))) == null || o == me || !c.Members.Contains(o.Id)) return Err; LeaveClan(o); return Ok;
                case "bbnre": return (c = ClanOf(arg)) == null ? Err : c.Owner;
                case "jjhgq": return (c = ClanOf(arg)) == null ? Err : Rating(c).ToString();
                case "ghfdp":
                {
                    if ((c = ClanOf(At(a, 0))) == null) return Err; var us = new List<User>(); if ((o = U(c.Owner)) != null) us.Add(o);
                    foreach (var m in c.Members) if (m != c.Owner && (o = U(m)) != null) us.Add(o); return Names(us);
                }
                case "gggdd":
                {
                    var cs = new List<Clan>(db.Clans.Values); cs.Sort((x, y) => Rating(y).CompareTo(Rating(x))); var b = new StringBuilder();
                    for (n = 0; n < cs.Count && n < Math.Min(100, Int(At(a, 0))); n++) b.Append(cs[n].Name).Append(';').Append(Rating(cs[n])).Append('|'); return b.Length == 0 ? Err : b.ToString();
                }

                // ----- amigos: amizade = os dois se seguem -----
                case "hhgap": return (o = U(At(a, 0))) == null ? Err : Names(Friends(o));
                case "jjhqr": { var x = U(At(a, 0)); var y = U(At(a, 1)); return x != null && y != null && Fr(x, y) ? "1" : "0"; }
                case "cxcqm": case "nnbda": // pedir amizade / seguir
                    if ((o = U(At(a, 0))) == null || o == me || o.Ban.Contains(me.Id) || me.Follow.Count >= 1000) return Err;
                    if (o.Follow.Contains(me.Id) && !me.Follow.Contains(o.Id) && (Friends(me).Count >= MaxFriends || Friends(o).Count >= MaxFriends)) return Err;
                    me.Ban.Remove(o.Id); me.Follow.Add(o.Id); db.Save(me); return Ok;
                case "vbbew": case "hytrw": // aceitar
                    if ((o = U(At(a, 0))) == null || o == me || !o.Follow.Contains(me.Id)) return Err; if (Fr(me, o)) return Ok;
                    if (Friends(me).Count >= MaxFriends || Friends(o).Count >= MaxFriends) return Err; me.Ban.Remove(o.Id); me.Follow.Add(o.Id); db.Save(me); return Ok;
                case "tttrz": case "hytrr": case "nnbzq": if (me.Follow.Remove(At(a, 0))) db.Save(me); return Ok;
                case "nnbgt": return (o = U(At(a, 0))) == null ? Err : Range(Followers(o), Int(At(a, 1)), Int(At(a, 2)));
                case "nnbpl": return (o = U(At(a, 0))) == null ? Err : Range(Following(o), Int(At(a, 1)), Int(At(a, 2)));
                case "dsweq": return (o = U(At(a, 0))) == null ? Err : Followers(o).Count + ";" + Following(o).Count;
                case "bbvfr": if ((o = U(At(a, 0))) == null || o == me) return Err; me.Follow.Remove(o.Id); if (o.Follow.Remove(me.Id)) db.Save(o); me.Ban.Add(o.Id); db.Save(me); return Ok;
                case "ooile": me.Ban.Remove(At(a, 0)); db.Save(me); return Ok;
                case "ytrcx": { var us = new List<User>(); foreach (var b in me.Ban) if ((o = U(b)) != null) us.Add(o); return Range(us, Int(At(a, 1)), Int(At(a, 2))); }
                case "ffrew": { var ids = new List<string>(me.Black); return ids.Count == 0 ? Err : string.Join(",", ids.ToArray()); }
                case "fvdqw": if (U(arg) == null) return Err; me.Black.Add(arg); db.Save(me); return Ok;
                case "hhtec": me.Black.Remove(arg); db.Save(me); return Ok;
            }
            if (!me.Admin) return Err; // daqui em diante, só quem tem admin=1 no arquivo do jogador
            switch (op)
            {
                case "jjkre": if ((o = U(At(a, 0))) == null || o == me) return Err; o.Banned = true; db.Save(o); return Ok;
                case "bbgtq": if ((p = Pic(At(a, 1))) == null) return Err; db.Delete(p); return Ok;
                case "hhgzq": if ((o = U(At(a, 2))) == null) return Err; o.Diamonds = Add(0, Int(At(a, 0))); o.Likes = Add(0, Int(At(a, 1))); db.Save(o); return Ok;
                case "jjjhq": return (p = Pic(At(a, 1))) == null ? Err : p.Likes.ToString();
            }
            return Err;
        }
    }
}
