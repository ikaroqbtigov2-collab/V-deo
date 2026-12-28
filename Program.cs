using System;
using System.IO;
using System.Net;
using System.Threading;

static class Program
{
    // Hospedagem por site (Render e parecidas): PORT, PIN e CHAVE chegam como variáveis de ambiente.
    static int Web(string dir)
    {
        int port; if (!int.TryParse(Environment.GetEnvironmentVariable("PORT"), out port)) port = 10000;
        string key = Environment.GetEnvironmentVariable("CHAVE") ?? "", pin = ""; foreach (char c in (Environment.GetEnvironmentVariable("PIN") ?? "").ToUpperInvariant()) if (c >= 'A' && c <= 'Z' || c >= '0' && c <= '9') pin += c;
        if (key.Length < 16) { Console.WriteLine("Falta a variável CHAVE (16 letras ou mais). Sem ela as contas não podem ser guardadas."); return 1; }
        if (pin.Length < 6) { Console.WriteLine("A variável PIN precisa ter 6 letras ou números, no mínimo."); return 1; }
        var s = new PixelServer.Server(dir, IPAddress.Loopback, null, true); s.OpenWeb(port, pin, key);
        Console.WriteLine("Servidor do Pixel Painter no ar.\nCódigo para digitar no jogo: " + (Environment.GetEnvironmentVariable("RENDER_EXTERNAL_HOSTNAME") ?? "ENDERECO") + "-(o PIN que você escolheu)");
        Thread.Sleep(Timeout.Infinite); return 0;
    }
    static int Main(string[] args)
    {
        try { Console.OutputEncoding = new System.Text.UTF8Encoding(false); } catch { }
        string dir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "dados"), pub = null; var ip = IPAddress.Any; bool cheats = true, online = false, only = false, web = false; int single = PixelServer.Server.TunnelPort; string relay = PixelServer.TunnelAddress.DefaultRelay;
        PixelServer.Log.Sink = t => Console.WriteLine(DateTime.Now.ToString("HH:mm:ss") + "  " + t);
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "--sem-trapacas") cheats = false;
            else if (args[i] == "--online") online = true;
            else if (args[i] == "--so-tunel") only = true;
            else if (args[i] == "--web") web = true;
            else if (args[i] == "--retransmissor" && i + 1 < args.Length) { online = true; relay = args[++i]; }
            else if (args[i] == "--porta" && i + 1 < args.Length) single = int.Parse(args[++i]);
            else if (args[i] == "--detalhes") PixelServer.Log.Verbose = true;
            else if (args[i] == "--dados" && i + 1 < args.Length) dir = args[++i];
            else if (args[i] == "--publico" && i + 1 < args.Length) pub = args[++i];
            else if (args[i] == "--ip" && i + 1 < args.Length) ip = IPAddress.Parse(args[++i]);
            else { Console.WriteLine("Uso: PixelServer [--dados pasta] [--ip endereço] [--publico endereço] [--online] [--porta 5100] [--retransmissor endereço] [--so-tunel] [--sem-trapacas] [--detalhes]"); return 1; }
        }
        if (web) return Web(dir);
        PixelServer.Server s; string pin;
        try { s = new PixelServer.Server(dir, only ? IPAddress.Loopback : ip, only ? null : pub, cheats); pin = s.OpenDirect(single, ip); if (online) s.GoOnline(relay); }
        catch (Exception e) { Console.WriteLine("Não consegui iniciar: " + e.Message + "\nVeja se o servidor já não está aberto em outra janela."); return 1; }
        Console.WriteLine("Servidor do Pixel Painter no ar.\nEndereço para digitar no jogo: " + (pub ?? PixelServer.Server.LocalAddress() ?? "127.0.0.1") + "\nPela internet, com a porta TCP " + single + " aberta: " + PixelServer.TunnelAddress.Code(pub ?? "SEU_ENDERECO", single, pin) + "\nDados salvos em: " + dir + "\nCtrl+C para fechar.\n");
        var quit = new ManualResetEvent(false); Console.CancelKeyPress += (o, e) => { e.Cancel = true; quit.Set(); };
        string last = ""; if (online) { for (int i = 0; i < 60 && s.Code == null; i++) Thread.Sleep(500); Console.WriteLine(s.Code != null ? "\n*** CÓDIGO DA SALA: " + s.Code + " ***\nPasse para os amigos digitarem no jogo.\n" : "Ainda sem retransmissor (" + s.OnlineError + "). Continuo tentando."); } string code = s.Code; while (!quit.WaitOne(10000)) { if (s.Code != code) { code = s.Code; Console.WriteLine("*** NOVO CÓDIGO DA SALA: " + code + " ***"); } var st = s.Status(); if (st != last) { last = st; Console.WriteLine(DateTime.Now.ToString("HH:mm:ss") + "  " + st); } }
        s.Stop(); return 0;
    }
}
