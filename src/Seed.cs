// Desenhos originais que enchem a galeria na primeira vez. O jogo só sai da tela
// de "conectando" depois de baixar 28 desenhos, então a galeria não pode nascer vazia.
using System;
using System.Collections.Generic;
using System.IO;

namespace PixelServer
{
    static class Seed
    {
        // tema do jogo, depois 16 linhas. Letras = cores da paleta; '.' = fundo.
        static readonly string[][] Art = {
            new[]{"8","................",".......aa.......","......aaaa......",".....aaaaaa.....","....aaaaaaaa....","...aaaaaaaaaa...","..aaaaaaaaaaaa..","...bbbbbbbbbb...","...bccbbbbccb...","...bccbbbbccb...","...bbbbddbbbb...","...bbbbddbbbb...","...bbbbddbbbb...","eeeeeeeeeeeeeeee","eeeeeeeeeeeeeeee","eeeeeeeeeeeeeeee"},
            new[]{"72","................",".....eeeee......","....eeeeeee.....","...eeaeeeeee....","...eeeeeeaee....","..eeeeeeeeeee...","..eeaeeeeeeee...","...eeeeeeaee....","....eeeeeee.....","......dd........","......dd........","......dd........",".....dddd.......","eeeeeeeeeeeeeeee","eeeeeeeeeeeeeeee","eeeeeeeeeeeeeeee"},
            new[]{"340","................","......aaa.......","......aaa.......","...aaaaaaaaa....","...aaacccaaa....","...aaacccaaa....","......aaa.......","......aaa.......",".......e........","...ee..e..ee....","....ee.e.ee.....",".....eeeee......",".......e........","dddddddddddddddd","dddddddddddddddd","dddddddddddddddd"},
            new[]{"48","................","................",".....g..........","................","......aaaaa.....","a...aaaaaaaaa...","aa.aaabaaaafaa..","aaaaaabaaaaaaaa.","aaaaaabaaaaaaaa.","aa.aaabaaaaaaa..","a...aaaaaaaaa...","......aaaaa.....","................","....g...........","dddddddddddddddd","dddddddddddddddd"},
            new[]{"12","................","...a.......a....","...aa.....aa....","...aaaaaaaaa....","...aaaaaaaaa....","...afaaaaafa....","...aaaabaaaa....","...aagaaagaa....","....aaaaaaa.....","....aaaaaaa..a..","...aaaaaaaaa..a.","...aabbbbbaa..a.","...aabbbbbaaaaa.","...aa.aaa.aa....","dddddddddddddddd","dddddddddddddddd"},
            new[]{"574","................","................","...aaa...aaa....","..aagaa.aaaaa...",".aagaaaaaaaaaa..",".aaaaaaaaaaaaa..",".aaaaaaaaaaaaa..",".aaaaaaaaaaaaa..","..aaaaaaaaaaa...","...aaaaaaaaa....","....aaaaaaa.....",".....aaaaa......","......aaa.......",".......a........","................","................"},
            new[]{"1141","................",".......c........",".......c........","......ccc.......","......ccc.......",".ccccccccccccc..","..cccfcccfccc...","...ccfcccfcc....","....ccccccc.....","....ccccccc.....","...cccccccccc...","...cccc.cccc....","..ccc.....ccc...","..c.........c...","................","................"},
            new[]{"373","................",".....ggggg......","....ggggggg.....","...ggggggggg....","...gffgggffg....","...gffgggffg....","...ggggggggg....","...ggggagggg....","...gggaaaggg....","...ggggggggg....","...ggggggggg....","...ggggggggg....","...gg.ggg.gg....","...g...g...g....","................","................"},
            new[]{"648",".......a........","......aaa.......","......aaa.......",".....ggggg......",".....gbbbg......",".....gbbbg......",".....ggggg......",".....ggggg......","....aggggga.....","...aagggggaa....","...aagggggaa....","...a.ggggg.a....","......ccc.......","......ccc.......",".......c........","................"},
            new[]{"6",".......a........",".......f........","...bbbbbbbbb....","...bccbbbccb....","...bccbbbccb....","...bbbbbbbbb....","...bfgfgfgfb....","...bbbbbbbbb....",".....fffff......",".b.aaaaaaaaa.b..",".bbaacaaacaabb..","...aaaaaaaaa....","...aaaaaaaaa....","....bb...bb.....","...bbb...bbb....","dddddddddddddddd"},
        };
        static readonly int[][] Pal = { // fundo, a..g
            new[]{0x8FD3F4,0xE4572E,0xF7E3C0,0xFFD23F,0x7A4B2A,0x4CAF50,0x222831,0xFFFFFF},
            new[]{0x2B2D5B,0xEF476F,0x5DADEC,0xFFD166,0x4A3F6B,0x06D6A0,0x14142B,0xF1F1FF},
            new[]{0xFFC4A3,0x9B5DE5,0xFEE440,0xFFFBE0,0xB5651D,0x2A9D8F,0x3D2645,0xFFF8F0} };

        public static void Fill(Store db)
        {
            var u = db.Create("museu pixel"); u.Bot = true; u.Diamonds = 0; u.Info = ""; u.LastLogin = u.Created; db.Save(u);
            long t = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds - 3600;
            for (int k = 0; k < Pal.Length; k++) foreach (var a in Art)
            { var p = db.AddPic(u, a[0], u.Created, 0, Draw(a, Pal[k], k)); p.Public = true; p.PublicAt = t++; db.Save(p); }
        }
        static byte[] Draw(string[] a, int[] pal, int k)
        {
            var px = new byte[144, 144];
            for (int y = 0; y < 144; y++) for (int x = 0; x < 144; x++)
            {
                char c = a[1 + y / 9][k == 1 ? 15 - x / 9 : x / 9]; int v = c >= 'a' && c <= 'g' ? c - 'a' + 1 : 0;
                if (v == 0 && ((x / 9) * 7 + (y / 9) * 13) % 29 == 0) v = 8; // salpicos no fundo
                px[y, x] = (byte)v;
            }
            var p9 = new int[9]; Array.Copy(pal, p9, 8);
            int bg = pal[0], hi = 0; for (int s = 0; s < 24; s += 8) hi |= Math.Min(255, (bg >> s & 255) + 28) << s; p9[8] = hi;
            return Png(px, p9);
        }
        // PNG de paleta, 4 bits por ponto, sem compressão: não depende de zlib no Android.
        static byte[] Png(byte[,] px, int[] pal)
        {
            var o = new MemoryStream(); o.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }, 0, 8);
            Chunk(o, "IHDR", new byte[] { 0, 0, 0, 144, 0, 0, 0, 144, 4, 3, 0, 0, 0 });
            var pl = new byte[pal.Length * 3]; for (int i = 0; i < pal.Length; i++) { pl[i * 3] = (byte)(pal[i] >> 16); pl[i * 3 + 1] = (byte)(pal[i] >> 8); pl[i * 3 + 2] = (byte)pal[i]; } Chunk(o, "PLTE", pl);
            var raw = new byte[144 * 73]; for (int y = 0; y < 144; y++) for (int x = 0; x < 72; x++) raw[y * 73 + 1 + x] = (byte)(px[y, x * 2] << 4 | px[y, x * 2 + 1]);
            uint s1 = 1, s2 = 0; foreach (var b in raw) { s1 = (s1 + b) % 65521; s2 = (s2 + s1) % 65521; }
            var z = new Buf(); z.U8(0x78); z.U8(1); z.U8(1); z.U8(raw.Length); z.U8(raw.Length >> 8); z.U8(~raw.Length); z.U8(~raw.Length >> 8); z.Put(raw, 0, raw.Length); z.I32((int)(s2 << 16 | s1));
            Chunk(o, "IDAT", z.ToArray()); Chunk(o, "IEND", new byte[0]); return o.ToArray();
        }
        static void Chunk(Stream o, string type, byte[] d)
        {
            var w = new Buf(); foreach (char c in type) w.U8(c); w.Put(d, 0, d.Length); var body = w.ToArray(); uint crc = 0xffffffff;
            foreach (var b in body) { crc ^= b; for (int i = 0; i < 8; i++) crc = (crc & 1) != 0 ? crc >> 1 ^ 0xEDB88320 : crc >> 1; }
            var h = new Buf(); h.I32(d.Length); h.Put(body, 0, body.Length); h.I32((int)~crc); var r = h.ToArray(); o.Write(r, 0, r.Length);
        }
    }
}
