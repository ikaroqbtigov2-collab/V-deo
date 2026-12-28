// Banco de dados em arquivos de texto simples: um por jogador, clã e desenho.
using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace PixelServer
{
    public sealed class User
    {
        public string Id = "", Reg = "", Google = "", Token = "", Name = "", Login = "", PassSalt = "", PassHash = "", SecretHash = "", Info = "", Clan = "", Items = "", LastLogin = "", Created = "", Skin = "";
        public int Likes, Diamonds, Streak, Wins; public long LastWin; public bool Admin, Banned, Bot, Rich;
        public HashSet<string> Follow = new HashSet<string>(), Ban = new HashSet<string>(), Black = new HashSet<string>(), LikedUsers = new HashSet<string>();
        public List<string> Mail = new List<string>();
    }
    public sealed class Clan { public string Name = "", Owner = ""; public List<string> Members = new List<string>(); }
    public sealed class Pic
    {
        public int Id; public string Owner = "", Theme = "0", Date = "", Uid = ""; public bool Public; public long PublicAt; public int Base;
        public HashSet<string> LikedBy = new HashSet<string>(); public int Likes { get { return Math.Max(0, Base) + LikedBy.Count; } }
    }

    public sealed class Store
    {
        public readonly object Gate = new object(); readonly string dir;
        public readonly Dictionary<string, User> Users = new Dictionary<string, User>(); public readonly Dictionary<string, string> ByToken = new Dictionary<string, string>();
        public readonly Dictionary<string, Clan> Clans = new Dictionary<string, Clan>(StringComparer.OrdinalIgnoreCase); public readonly SortedDictionary<int, Pic> Pics = new SortedDictionary<int, Pic>();
        readonly RNGCryptoServiceProvider rng = new RNGCryptoServiceProvider(); int nextPic = 1; long clock;
        // Nome e data de cada registro que vale a pena copiar para os celulares (ver Web.cs).
        public readonly Dictionary<string, long> Items = new Dictionary<string, long>();
        long Now() { return clock = Math.Max(DateTime.UtcNow.Ticks, clock + 1); }
        long Seen(Map m) { long t = m.L("mod"); clock = Math.Max(clock, t); return t; }

        public Store(string d)
        {
            dir = d; foreach (var s in new[] { "jogadores", "clas", "desenhos", "skins" }) Directory.CreateDirectory(Path.Combine(dir, s));
            foreach (var m in Load("jogadores")) AddUser(m);
            foreach (var m in Load("clas")) AddClan(m);
            foreach (var m in Load("desenhos")) if (File.Exists(PicPath(m.I("id")))) AddPic(m);
            foreach (var f in Directory.GetFiles(Path.Combine(dir, "skins"), "*.pxm")) Items["S:" + Path.GetFileNameWithoutExtension(f)] = File.GetLastWriteTimeUtc(f).Ticks;
        }
        void AddUser(Map m)
        {
                var u = new User { Id = m["id"], Reg = m["reg"], Google = m["google"], Token = m["token"], Name = m["nome"], Login = m["login"], PassSalt = m["sal"], PassHash = m["senha"], SecretHash = m["secreta"],
                    Info = m["info"], Clan = m["cla"], Items = m["itens"], LastLogin = m["ultimo"], Created = m["criado"], Likes = m.I("likes"), Diamonds = m.I("diamantes"), Streak = m.I("sequencia"), Wins = m.I("vitorias"), LastWin = m.L("ultimavitoria"),
                    Admin = m["admin"] == "1", Banned = m["banido"] == "1", Bot = m["bot"] == "1", Rich = m["infinito"] == "1", Skin = m["skin3d"], Follow = m.S("segue"), Ban = m.S("bloqueia"), Black = m.S("listanegra"), LikedUsers = m.S("curtiu"), Mail = m.Ls("correio") };
                if (u.Id == "") return; Users[u.Id] = u; if (u.Token != "") ByToken[u.Token] = u.Id; if (!u.Bot) Items["U:" + u.Id] = Seen(m);
        }
        void AddClan(Map m) { var c = new Clan { Name = m["nome"], Owner = m["dono"], Members = m.Ls("membros") }; if (c.Name != "") { Clans[c.Name] = c; Items["C:" + ClanFile(c.Name)] = Seen(m); } }
        void AddPic(Map m)
        {
                var p = new Pic { Id = m.I("id"), Owner = m["dono"], Theme = m["tema"], Date = m["data"], Public = m["publico"] == "1", PublicAt = m.L("publicadoem"), Base = m.I("base"), Uid = m["uid"], LikedBy = m.S("curtidas") };
                if (p.Id <= 0) return; if (p.Uid == "") p.Uid = RandomHex(8); Pics[p.Id] = p; nextPic = Math.Max(nextPic, p.Id + 1); if (Human(p.Owner)) Items["P:" + p.Uid] = Seen(m);
        }
        sealed class Map
        {
            public Dictionary<string, string> D = new Dictionary<string, string>();
            public string this[string k] { get { string v; return D.TryGetValue(k, out v) ? v : ""; } }
            public int I(string k) { int v; int.TryParse(this[k], out v); return v; } public long L(string k) { long v; long.TryParse(this[k], out v); return v; }
            public List<string> Ls(string k) { var l = new List<string>(); if (this[k] != "") foreach (var s in this[k].Split('\u0001')) l.Add(s); return l; }
            public HashSet<string> S(string k) { return new HashSet<string>(Ls(k)); }
        }
        static string Esc(string s) { return s.Replace("\\", "\\\\").Replace("\n", "\\n").Replace("\r", "\\r"); }
        static string Un(string s)
        { var b = new StringBuilder(); for (int i = 0; i < s.Length; i++) if (s[i] == '\\' && i + 1 < s.Length) { i++; b.Append(s[i] == 'n' ? '\n' : s[i] == 'r' ? '\r' : s[i]); } else b.Append(s[i]); return b.ToString(); }
        List<Map> Load(string sub)
        {
            var l = new List<Map>(); string d = Path.Combine(dir, sub);
            foreach (var t in Directory.GetFiles(d, "*.tmp")) { var f = t.Substring(0, t.Length - 4); try { if (!File.Exists(f)) File.Move(t, f); else File.Delete(t); } catch (IOException) { } }
            foreach (var f in Directory.GetFiles(d, "*.txt"))
                try
                {
                    var m = new Map(); foreach (var line in File.ReadAllLines(f, Encoding.UTF8)) { int i = line.IndexOf('='); if (i > 0) m.D[line.Substring(0, i)] = Un(line.Substring(i + 1)); }
                    l.Add(m);
                }
                catch (Exception e) { Log.I("arquivo ignorado: " + Path.GetFileName(f) + " (" + e.Message + ")"); }
            return l;
        }
        static void Write(string path, string text)
        { string t = path + ".tmp"; File.WriteAllText(t, text, new UTF8Encoding(false)); if (File.Exists(path)) File.Delete(path); File.Move(t, path); }
        static string J(IEnumerable<string> l) { var a = new List<string>(l); return string.Join("\u0001", a.ToArray()); }
        void Put(string sub, string file, params object[] kv)
        { var b = new StringBuilder(); for (int i = 0; i < kv.Length; i += 2) { var v = kv[i + 1]; b.Append(kv[i]).Append('=').Append(Esc(v is bool ? ((bool)v ? "1" : "0") : Convert.ToString(v))).Append('\n'); } Write(Path.Combine(Path.Combine(dir, sub), file + ".txt"), b.ToString()); }

        bool Human(string id) { User u; return !Users.TryGetValue(id, out u) || !u.Bot; }
        void Gone(string name) { if (Items.Remove(name)) Items["X:" + name] = Now(); }
        public bool Wants(string name, long mod)
        { long v; if (name.StartsWith("X:")) { string n = name.Substring(2); return !(Items.TryGetValue(name, out v) && v >= mod) && !(Items.TryGetValue(n, out v) && v > mod); } return !(Items.TryGetValue(name, out v) && v >= mod) && !(Items.TryGetValue("X:" + name, out v) && v >= mod); }
        Pic ByUid(string uid) { foreach (var p in Pics.Values) if (p.Uid == uid) return p; return null; }
        public byte[] Export(string name)
        {
            string n = name.Substring(2);
            switch (name[0])
            {
                case 'U': return File.ReadAllBytes(Path.Combine(Path.Combine(dir, "jogadores"), n + ".txt"));
                case 'C': return File.ReadAllBytes(Path.Combine(Path.Combine(dir, "clas"), n + ".txt"));
                case 'S': return Skin(n);
                case 'P': var p = ByUid(n); if (p == null) return null; var t = File.ReadAllBytes(Path.Combine(Path.Combine(dir, "desenhos"), p.Id + ".txt")); var i = Image(p); var o = new MemoryStream(); var w = new BinaryWriter(o); w.Write(t.Length); w.Write(t); w.Write(i); w.Flush(); return o.ToArray();
                default: return new byte[0];
            }
        }
        /// Recebe um registro de uma cópia. Só entra se for mais novo que o daqui.
        public bool Import(string name, long mod, byte[] d)
        {
            if (!Wants(name, mod)) return false; string n = name.Substring(2); clock = Math.Max(clock, mod);
            switch (name[0])
            {
                case 'U': { var m = Parse(d); if (m["id"] != n || !Digits(n)) return false; User old; if (Users.TryGetValue(n, out old)) ByToken.Remove(old.Token); var same = ByName(m["nome"]); AddUser(m); Users[n].Bot = false; Write(FileOf("jogadores", n), Text(m, mod));
                        // Nome repetido: a conta que já existia fica com ele, e a criada enquanto o servidor estava vazio ganha um número.
                        if (same != null && same.Id != n) { same.Name = ""; same.Name = FreeName(m["nome"]); Save(same); } break; }
                case 'C': { var m = Parse(d); if (ClanFile(m["nome"]) != n) return false; AddClan(m); Write(FileOf("clas", n), Text(m, mod)); break; }
                case 'P':
                    {
                        int k = BitConverter.ToInt32(d, 0); var t = new byte[k]; Buffer.BlockCopy(d, 4, t, 0, k); var png = new byte[d.Length - 4 - k]; Buffer.BlockCopy(d, 4 + k, png, 0, png.Length); var m = Parse(t); if (m["uid"] != n) return false;
                        var old = ByUid(n); int id = old != null ? old.Id : m.I("id"); if (id <= 0 || old == null && Pics.ContainsKey(id)) id = nextPic; m.D["id"] = id.ToString(); File.WriteAllBytes(PicPath(id), png); AddPic(m); Write(FileOf("desenhos", id.ToString()), Text(m, mod)); break;
                    }
                case 'S': if (!IsHash(n)) return false; using (var sha = new SHA1Managed()) if (BitConverter.ToString(sha.ComputeHash(d)).Replace("-", "") != n) return false; File.WriteAllBytes(SkinPath(n), d); break;
                case 'X':
                    if (n.Length < 3) return false; string g = n.Substring(2); if (n[0] == 'P') { var p = ByUid(g); if (p != null) Delete(p); } else if (n[0] == 'C') { foreach (var c in new List<Clan>(Clans.Values)) if (ClanFile(c.Name) == g) Delete(c); } else if (n[0] == 'S' && IsHash(g)) { foreach (var u in Users.Values) if (u.Skin == g) return false; File.Delete(SkinPath(g)); Items.Remove(n); }
                    break;
                default: return false;
            }
            Items[name] = mod; if (name[0] != 'X') Items.Remove("X:" + name); return true;
        }
        static bool Digits(string s) { foreach (char c in s) if (c < '0' || c > '9') return false; return s != ""; }
        string FileOf(string sub, string f) { return Path.Combine(Path.Combine(dir, sub), f + ".txt"); }
        static Map Parse(byte[] d) { var m = new Map(); foreach (var line in Encoding.UTF8.GetString(d).Split('\n')) { int i = line.IndexOf('='); if (i > 0) m.D[line.Substring(0, i)] = Un(line.Substring(i + 1)); } return m; }
        static string Text(Map m, long mod) { m.D["mod"] = mod.ToString(); var b = new StringBuilder(); foreach (var x in m.D) b.Append(x.Key).Append('=').Append(Esc(x.Value)).Append('\n'); return b.ToString(); }

        public void Save(User u)
        {
            long t = Now(); if (!u.Bot) Items["U:" + u.Id] = t;
            Put("jogadores", u.Id, "mod", t, "id", u.Id, "nome", u.Name, "admin", u.Admin, "banido", u.Banned, "bot", u.Bot, "infinito", u.Rich, "skin3d", u.Skin, "likes", u.Likes, "diamantes", u.Diamonds, "vitorias", u.Wins, "sequencia", u.Streak, "ultimavitoria", u.LastWin, "itens", u.Items, "cla", u.Clan,
                "info", u.Info, "login", u.Login, "sal", u.PassSalt, "senha", u.PassHash, "secreta", u.SecretHash, "reg", u.Reg, "google", u.Google, "token", u.Token, "criado", u.Created, "ultimo", u.LastLogin,
                "segue", J(u.Follow), "bloqueia", J(u.Ban), "listanegra", J(u.Black), "curtiu", J(u.LikedUsers), "correio", J(u.Mail));
        }
        static string ClanFile(string n) { return BitConverter.ToString(Encoding.UTF8.GetBytes(n.ToLowerInvariant())).Replace("-", ""); }
        public void Save(Clan c) { long t = Now(); Items["C:" + ClanFile(c.Name)] = t; Put("clas", ClanFile(c.Name), "mod", t, "nome", c.Name, "dono", c.Owner, "membros", J(c.Members)); }
        public void Delete(Clan c) { Gone("C:" + ClanFile(c.Name)); Clans.Remove(c.Name); File.Delete(Path.Combine(Path.Combine(dir, "clas"), ClanFile(c.Name) + ".txt")); }
        string PicPath(int id) { return Path.Combine(Path.Combine(dir, "desenhos"), id + ".png"); }
        public void Save(Pic p) { long t = Now(); if (Human(p.Owner)) Items["P:" + p.Uid] = t; Put("desenhos", p.Id.ToString(), "mod", t, "uid", p.Uid, "id", p.Id, "dono", p.Owner, "tema", p.Theme, "data", p.Date, "publico", p.Public, "publicadoem", p.PublicAt, "base", p.Base, "curtidas", J(p.LikedBy)); }
        public byte[] Image(Pic p) { return File.ReadAllBytes(PicPath(p.Id)); }
        public Pic AddPic(User u, string theme, string date, int likes, byte[] png)
        { var p = new Pic { Id = nextPic++, Owner = u.Id, Theme = theme, Date = date, Base = likes, Uid = RandomHex(8) }; File.WriteAllBytes(PicPath(p.Id), png); Pics[p.Id] = p; Save(p); return p; }
        public void Delete(Pic p) { Gone("P:" + p.Uid); Pics.Remove(p.Id); File.Delete(Path.Combine(Path.Combine(dir, "desenhos"), p.Id + ".txt")); File.Delete(PicPath(p.Id)); }

        // Skins 3D: um arquivo por conteúdo, com o SHA-1 como nome.
        static bool IsHash(string h) { if (h.Length != 40) return false; foreach (char c in h) if (!(c >= '0' && c <= '9' || c >= 'A' && c <= 'F')) return false; return true; }
        string SkinPath(string h) { return Path.Combine(Path.Combine(dir, "skins"), h + ".pxm"); }
        public byte[] Skin(string h) { return IsHash(h) && File.Exists(SkinPath(h)) ? File.ReadAllBytes(SkinPath(h)) : null; }
        public void SetSkin(User u, byte[] d)
        {
            string old = u.Skin, h = ""; if (d != null) { using (var sha = new SHA1Managed()) h = BitConverter.ToString(sha.ComputeHash(d)).Replace("-", ""); if (!File.Exists(SkinPath(h))) File.WriteAllBytes(SkinPath(h), d); if (!Items.ContainsKey("S:" + h)) Items["S:" + h] = Now(); }
            u.Skin = h; Save(u); if (!IsHash(old) || old == h) return;
            foreach (var x in Users.Values) if (x.Skin == old) return; Gone("S:" + old); File.Delete(SkinPath(old));
        }
        public string RandomHex(int n) { var b = new byte[n]; rng.GetBytes(b); return BitConverter.ToString(b).Replace("-", ""); }
        public User Create(string name)
        {
            string id; var b = new byte[4];
            do { rng.GetBytes(b); id = (10000000 + BitConverter.ToUInt32(b, 0) % 90000000).ToString(); } while (Users.ContainsKey(id));
            var u = new User { Id = id, Token = "K" + RandomHex(16), Name = FreeName(name), Diamonds = 100, Created = DateTime.Now.ToString("yyyy-MM-dd") };
            Users[id] = u; ByToken[u.Token] = id; return u;
        }
        // Senhas ficam só como hash com sal (PBKDF2).
        public static string Hash(string salt, string s) { return Convert.ToBase64String(new Rfc2898DeriveBytes(s, Encoding.UTF8.GetBytes("pixel" + salt), 4000).GetBytes(32)); }
        public User ByName(string n) { foreach (var u in Users.Values) if (string.Equals(u.Name, n, StringComparison.OrdinalIgnoreCase)) return u; return null; }
        public string FreeName(string n)
        { n = Clean(n, 13); if (n == "") n = "jogador"; if (ByName(n) == null) return n; for (int i = 2; ; i++) { string s = i.ToString(), c = n.Substring(0, Math.Min(n.Length, 13 - s.Length)) + s; if (ByName(c) == null) return c; } }
        public static string Clean(string s, int max)
        { var b = new StringBuilder(); foreach (char c in s ?? "") if (c >= ' ' && "'|;$§¬\ue000:,/^\u007f".IndexOf(c) < 0) b.Append(c); s = b.ToString().Trim(); return s.Length > max ? s.Substring(0, max).Trim() : s; }
    }
}
