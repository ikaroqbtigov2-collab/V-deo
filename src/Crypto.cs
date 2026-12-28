// Troca de chaves Diffie-Hellman (grupo Oakley 768, gerador 22) + AES-256-CBC,
// a mesma combinação que o cliente do jogo usa ao entrar.
using System;
using System.Security.Cryptography;

namespace PixelServer
{
    public sealed class Crypto
    {
        static readonly byte[] Prime = {
            255,255,255,255,255,255,255,255,201,15,218,162,33,104,194,52,196,198,98,139,128,220,28,209,
            41,2,78,8,138,103,204,116,2,11,190,166,59,19,155,34,81,74,8,121,142,52,4,221,239,149,25,179,
            205,58,67,27,48,43,10,109,242,95,20,55,79,225,53,109,109,81,194,69,228,133,181,118,98,94,126,198,
            244,76,66,233,166,58,54,32,255,255,255,255,255,255,255,255 };
        static readonly uint[] M = FromBytes(Prime);
        const int N = 24;
        readonly byte[] key;
        public readonly byte[] PublicKey;

        // Par de chaves avulso, usado pelo túnel: gera a parte pública e depois combina com a do outro lado.
        public static byte[] NewSecret(out byte[] pub) { var s = new byte[20]; new RNGCryptoServiceProvider().GetBytes(s); var g = new uint[N]; g[0] = 22; pub = ToBytes(ModPow(g, s)); return s; }
        public static byte[] Combine(byte[] secret, byte[] other)
        { if (other == null || other.Length < 90 || other.Length > 96) throw new FormatException("chave"); var o = FromBytes(other); bool less = false; for (int i = N - 1; i >= 0; i--) if (o[i] != M[i]) { less = o[i] < M[i]; break; } if (!less) throw new FormatException("chave"); return ToBytes(ModPow(o, secret)); }

        public Crypto(byte[] clientKey)
        {
            if (clientKey == null || clientKey.Length == 0 || clientKey.Length > 96) throw new FormatException("chave");
            var secret = new byte[20]; new RNGCryptoServiceProvider().GetBytes(secret);
            var g = new uint[N]; g[0] = 22;
            PublicKey = ToBytes(ModPow(g, secret));
            var shared = ToBytes(ModPow(FromBytes(clientKey), secret));
            using (var sha = new SHA256Managed()) key = sha.ComputeHash(shared);
        }
        RijndaelManaged Aes()
        { var a = new RijndaelManaged(); a.Key = key; a.IV = new byte[16]; a.Padding = PaddingMode.PKCS7; return a; }
        public byte[] Encrypt(byte[] d, int o, int n) { using (var a = Aes()) using (var t = a.CreateEncryptor()) return t.TransformFinalBlock(d, o, n); }
        public byte[] Decrypt(byte[] d, int o, int n) { using (var a = Aes()) using (var t = a.CreateDecryptor()) return t.TransformFinalBlock(d, o, n); }

        static uint[] FromBytes(byte[] b)
        { var r = new uint[N]; for (int i = 0; i < b.Length; i++) { int p = b.Length - 1 - i; r[i / 4] |= (uint)b[p] << (8 * (i % 4)); } return r; }
        static byte[] ToBytes(uint[] v)
        {
            int n = N * 4; while (n > 1 && (byte)(v[(n - 1) / 4] >> (8 * ((n - 1) % 4))) == 0) n--;
            var r = new byte[n]; for (int i = 0; i < n; i++) r[n - 1 - i] = (byte)(v[i / 4] >> (8 * (i % 4))); return r;
        }
        static uint[] ModPow(uint[] b, byte[] e)
        {
            var r = new uint[N]; r[0] = 1;
            for (int i = 0; i < e.Length * 8; i++)
            { r = Mul(r, r); if ((e[i / 8] >> (7 - i % 8) & 1) != 0) r = Mul(r, b); }
            return r;
        }
        // Dobra e soma, reduzindo a cada passo. 768 x 320 passos: poucos milissegundos.
        static uint[] Mul(uint[] a, uint[] b)
        {
            var r = new uint[N];
            for (int i = N * 32 - 1; i >= 0; i--)
            { AddMod(r, r); if ((b[i / 32] >> (i % 32) & 1) != 0) AddMod(r, a); }
            return r;
        }
        static void AddMod(uint[] r, uint[] x)
        {
            ulong c = 0;
            for (int i = 0; i < N; i++) { c += (ulong)r[i] + x[i]; r[i] = (uint)c; c >>= 32; }
            bool ge = c != 0;
            if (!ge) { ge = true; for (int i = N - 1; i >= 0; i--) if (r[i] != M[i]) { ge = r[i] > M[i]; break; } }
            if (!ge) return;
            long bw = 0;
            for (int i = 0; i < N; i++) { long d = (long)r[i] - M[i] + bw; r[i] = (uint)d; bw = d >> 32; }
        }
    }
}
