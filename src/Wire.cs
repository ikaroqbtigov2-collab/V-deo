// Formato binário "GpBinaryV16" usado pelo cliente Photon do jogo.
// Cada valor é guardado como bytes crus (código do tipo + conteúdo). O servidor
// repassa os dados sem precisar entender tipos próprios do Unity (Vector3 etc.).
using System;
using System.Collections.Generic;
using System.Text;

namespace PixelServer
{
    public sealed class Raw : IEquatable<Raw>
    {
        public readonly byte[] B;
        readonly int hash;
        public Raw(byte[] b) { B = b; int h = 17; for (int i = 0; i < b.Length; i++) h = h * 31 + b[i]; hash = h; }
        public bool Equals(Raw o)
        {
            if ((object)o == null || o.hash != hash || o.B.Length != B.Length) return false;
            for (int i = 0; i < B.Length; i++) if (B[i] != o.B[i]) return false;
            return true;
        }
        public override bool Equals(object o) { return Equals(o as Raw); }
        public override int GetHashCode() { return hash; }

        public static readonly Raw Null = new Raw(new byte[] { 42 });
        public static Raw Byte(byte v) { return new Raw(new byte[] { 98, v }); }
        public static Raw Bool(bool v) { return new Raw(new byte[] { 111, (byte)(v ? 1 : 0) }); }
        public static Raw Int(int v) { return new Raw(new byte[] { 105, (byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v }); }
        public static Raw Str(string s) { var w = new Buf(); w.U8(115); w.Str(s); return new Raw(w.ToArray()); }
        public static Raw Bytes(byte[] d) { var w = new Buf(); w.U8(120); w.I32(d.Length); w.Put(d, 0, d.Length); return new Raw(w.ToArray()); }
        public static Raw Strs(IList<string> a)
        { var w = new Buf(); w.U8(97); w.I16(a.Count); foreach (var s in a) w.Str(s); return new Raw(w.ToArray()); }
        public static Raw Ints(IList<int> a)
        { var w = new Buf(); w.U8(121); w.I16(a.Count); w.U8(105); foreach (var i in a) w.I32(i); return new Raw(w.ToArray()); }
        public static Raw Bools(bool[] a)
        { var w = new Buf(); w.U8(121); w.I16(a.Length); w.U8(111); foreach (var b in a) w.U8((byte)(b ? 1 : 0)); return new Raw(w.ToArray()); }
        public static Raw Table(Dictionary<Raw, Raw> t)
        {
            var w = new Buf(); w.U8(104); w.I16(t.Count);
            foreach (var kv in t) { w.Put(kv.Key.B, 0, kv.Key.B.Length); w.Put(kv.Value.B, 0, kv.Value.B.Length); }
            return new Raw(w.ToArray());
        }

        public bool IsNull { get { return B[0] == 42 || B[0] == 0; } }
        public string AsStr() { return B[0] == 115 ? Encoding.UTF8.GetString(B, 3, B.Length - 3) : null; }
        public int AsInt(int def)
        {
            if (B[0] == 105) return (B[1] << 24) | (B[2] << 16) | (B[3] << 8) | B[4];
            if (B[0] == 98) return B[1];
            if (B[0] == 107) return (short)((B[1] << 8) | B[2]);
            return def;
        }
        public bool AsBool(bool def) { return B[0] == 111 ? B[1] != 0 : def; }
        public byte[] AsBytes()
        { if (B[0] != 120) return null; var r = new byte[B.Length - 5]; Buffer.BlockCopy(B, 5, r, 0, r.Length); return r; }
        public Dictionary<Raw, Raw> AsTable()
        {
            var t = new Dictionary<Raw, Raw>();
            if (B[0] != 104) return t;
            var r = new Rd(B, 1); int n = r.I16();
            for (int i = 0; i < n; i++) { var k = r.Val(); t[k] = r.Val(); }
            return t;
        }
        public List<int> AsInts()
        {
            var l = new List<int>(); var r = new Rd(B, 1);
            if (B[0] == 121) { int n = r.I16(); if (r.U8() == 105) for (int i = 0; i < n; i++) l.Add(r.I32()); }
            else if (B[0] == 110) { int n = r.I32(); for (int i = 0; i < n; i++) l.Add(r.I32()); }
            return l;
        }
        // Qualquer vetor simples, elemento a elemento, com o código do tipo recolocado.
        public List<string> AsStrs()
        {
            var l = new List<string>(); var r = new Rd(B, 1);
            if (B[0] == 97) { int n = r.I16(); for (int i = 0; i < n; i++) l.Add(r.Str()); }
            else if (B[0] == 121) { int n = r.I16(); if (r.U8() == 115) for (int i = 0; i < n; i++) l.Add(r.Str()); }
            return l;
        }
    }

    public sealed class Buf
    {
        byte[] b = new byte[64]; public int Len;
        void Need(int n) { if (Len + n > b.Length) Array.Resize(ref b, Math.Max(b.Length * 2, Len + n)); }
        public void U8(int v) { Need(1); b[Len++] = (byte)v; }
        public void I16(int v) { Need(2); b[Len++] = (byte)(v >> 8); b[Len++] = (byte)v; }
        public void I32(int v) { Need(4); b[Len++] = (byte)(v >> 24); b[Len++] = (byte)(v >> 16); b[Len++] = (byte)(v >> 8); b[Len++] = (byte)v; }
        public void Put(byte[] d, int o, int n) { Need(n); Buffer.BlockCopy(d, o, b, Len, n); Len += n; }
        public void Str(string s) { var d = Encoding.UTF8.GetBytes(s ?? ""); I16(d.Length); Put(d, 0, d.Length); }
        public byte[] ToArray() { var r = new byte[Len]; Buffer.BlockCopy(b, 0, r, 0, Len); return r; }
    }

    // Leitor com checagem de limites: pacote malformado gera FormatException e é descartado.
    public sealed class Rd
    {
        readonly byte[] b; public int P; int depth;
        public Rd(byte[] d, int p) { b = d; P = p; }
        void Need(int n) { if (n < 0 || n > b.Length - P) throw new FormatException("pacote curto"); }
        public int U8() { Need(1); return b[P++]; }
        public int I16() { Need(2); int v = (short)((b[P] << 8) | b[P + 1]); P += 2; if (v < 0) throw new FormatException("tamanho"); return v; }
        public int I32() { Need(4); int v = (b[P] << 24) | (b[P + 1] << 16) | (b[P + 2] << 8) | b[P + 3]; P += 4; return v; }
        public string Str() { int n = I16(); Need(n); var s = Encoding.UTF8.GetString(b, P, n); P += n; return s; }
        void Skip(int n) { Need(n); P += n; }
        public Raw Val() { int s = P; SkipVal(U8()); var r = new byte[P - s]; Buffer.BlockCopy(b, s, r, 0, r.Length); return new Raw(r); }
        void SkipVal(int t)
        {
            if (++depth > 32) throw new FormatException("aninhado demais");
            int n;
            switch (t)
            {
                case 0: case 42: break;
                case 98: case 111: Skip(1); break;
                case 107: Skip(2); break;
                case 105: case 102: Skip(4); break;
                case 108: case 100: Skip(8); break;
                case 115: Skip(I16()); break;
                case 120: Skip(I32()); break;
                case 110: n = I32(); if (n < 0 || n > 1 << 20) throw new FormatException(); Skip(n * 4); break;
                case 97: n = I16(); while (n-- > 0) Skip(I16()); break;
                case 122: n = I16(); while (n-- > 0) SkipVal(U8()); break;
                case 104: n = I16(); while (n-- > 0) { SkipVal(U8()); SkipVal(U8()); } break;
                case 99: Skip(1); Skip(I16()); break;
                case 68: { int k = U8(), v = U8(); SkipDict(k, v); break; }
                case 101: case 113: Skip(1); SkipParams(); break;
                case 121:
                    n = I16(); { int e = U8();
                    if (e == 99) { Skip(1); while (n-- > 0) Skip(I16()); }
                    else if (e == 68) { int k = U8(), v = U8(); while (n-- > 0) SkipDict(k, v); }
                    else if (e == 0 || e == 42) throw new FormatException();
                    else while (n-- > 0) SkipVal(e); }
                    break;
                default: throw new FormatException("tipo " + t);
            }
            depth--;
        }
        void SkipDict(int k, int v)
        { int n = I16(); while (n-- > 0) { SkipVal(k == 0 || k == 42 ? U8() : k); SkipVal(v == 0 || v == 42 ? U8() : v); } }
        void SkipParams() { int n = I16(); while (n-- > 0) { Skip(1); SkipVal(U8()); } }
        public Dictionary<byte, Raw> Params()
        { var d = new Dictionary<byte, Raw>(); int n = I16(); while (n-- > 0) { byte k = (byte)U8(); d[k] = Val(); } return d; }
    }

    public static class Msg
    {
        static void Params(Buf w, Dictionary<byte, Raw> p)
        { w.I16(p == null ? 0 : p.Count); if (p != null) foreach (var kv in p) { w.U8(kv.Key); w.Put(kv.Value.B, 0, kv.Value.B.Length); } }
        public static byte[] Response(int type, byte op, int code, string debug, Dictionary<byte, Raw> p, Crypto enc)
        {
            var w = new Buf(); w.U8(op); w.I16(code);
            if (string.IsNullOrEmpty(debug)) w.U8(42); else { w.U8(115); w.Str(debug); }
            Params(w, p); return Wrap(type, w, enc);
        }
        public static byte[] Event(byte code, Dictionary<byte, Raw> p) { var w = new Buf(); w.U8(code); Params(w, p); return Wrap(4, w, null); }
        static byte[] Wrap(int type, Buf body, Crypto enc)
        {
            var d = body.ToArray(); if (enc != null) d = enc.Encrypt(d, 0, d.Length);
            var w = new Buf(); w.U8(243); w.U8(enc != null ? type | 0x80 : type); w.Put(d, 0, d.Length); return w.ToArray();
        }
    }
}
