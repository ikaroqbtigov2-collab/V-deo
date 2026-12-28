using System;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;

namespace PixelServer
{
    public sealed class Server
    {
        public const int ChatPort = 5105, DataPort = 5115, MasterPort = 5055, GamePort = 5056, NamePort = 5058, TunnelPort = 5100;
        readonly Store db; readonly string dir; readonly IPAddress ip; TunnelServer tunnel; Relay relay; TcpHost direct; DataServer data; ChatServer chat; PhotonServer photon;
        public Server(string dir, IPAddress ip, string publicAddress, bool cheats = true)
        {
            this.dir = dir; this.ip = ip; db = new Store(dir); if (db.Pics.Count == 0) Seed.Fill(db);
            try
            {
                chat = new ChatServer(db, ip, ChatPort); data = new DataServer(db, ip, DataPort, () => chat.Online) { Cheats = cheats };
                photon = new PhotonServer(ip, MasterPort, GamePort, NamePort) { PublicAddress = publicAddress };
            }
            catch { Stop(); throw; }
        }
        // ---------- jogar pela internet ----------
        // O PIN e a porta ficam guardados, para o código da sala continuar o mesmo.
        string OnlineFile { get { return System.IO.Path.Combine(dir, "online.txt"); } }
        string[] ReadOnline() { try { var a = System.IO.File.ReadAllText(OnlineFile).Trim().Split('-'); if (a.Length == 2 && a[1].Length >= 6) return a; } catch { } return new[] { "0", TunnelAddress.NewPin() }; }
        TunnelServer Tunnel() { if (tunnel == null) { tunnel = new TunnelServer(ReadOnline()[1], ip.Equals(IPAddress.Any) ? IPAddress.Loopback : ip); SaveOnline(int.Parse(ReadOnline()[0])); } return tunnel; }
        void SaveOnline(int port) { try { System.IO.File.WriteAllText(OnlineFile, port + "-" + tunnel.Pin); } catch { } }
        /// Porta única para servidor com endereço público (VPS): basta liberar TCP 5100.
        public string OpenDirect(int port, IPAddress on) { var t = Tunnel(); direct = new TcpHost(on, port, t.Handle); return t.Pin; }
        /// Servidor hospedado como site: uma porta HTTP. O disco some quando a hospedagem reinicia, então as contas ficam copiadas nos celulares.
        public void OpenWeb(int port, string pin, string secret) { tunnel = new TunnelServer(pin, IPAddress.Loopback) { Copies = new Backup(db, secret) }; direct = new TcpHost(IPAddress.Any, port, c => tunnel.Handle(c, () => tunnel.Count == 0 ? "Ninguém jogando agora." : "Jogando agora: " + tunnel.Count)); }
        /// Abre a sala por um retransmissor público, sem mexer no roteador.
        public void GoOnline(string relayHost) { if (relay != null) return; var t = Tunnel(); int port; int.TryParse(ReadOnline()[0], out port); relay = new Relay(relayHost, port, t, SaveOnline); }
        public string Code { get { return relay == null || relay.Port == 0 ? null : TunnelAddress.Code(relay.Host, relay.Port, tunnel.Pin); } }
        public string OnlineError { get { return relay == null ? null : relay.Error; } }
        public void Stop() { if (relay != null) relay.Stop(); if (direct != null) direct.Stop(); if (tunnel != null) tunnel.Stop(); if (data != null) data.Stop(); if (chat != null) chat.Stop(); if (photon != null) photon.Stop(); }
        public string Status() { return chat.Online + " online, " + photon.Stats() + (tunnel == null ? "" : ", " + tunnel.Count + " pela internet"); }
        /// Endereço desta máquina na rede local (não envia nada; só consulta a rota).
        public static string LocalAddress()
        {
            foreach (var probe in new[] { "8.8.8.8", "192.168.0.1", "192.168.43.1", "10.0.0.1" })
                try { using (var s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp)) { s.Connect(new IPEndPoint(IPAddress.Parse(probe), 9)); var a = ((IPEndPoint)s.LocalEndPoint).Address; if (!IPAddress.IsLoopback(a) && !a.Equals(IPAddress.Any)) return a.ToString(); } } catch { }
            return null;
        }
    }
}
