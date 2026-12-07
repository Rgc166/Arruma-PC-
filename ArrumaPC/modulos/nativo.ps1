# =====================================================================
#  1. CÓDIGO NATIVO (C#): listar, medir, apagar e reciclar com segurança
# =====================================================================
# Por que C#? (a) varrer projetos Unity com 100 mil arquivos é lento em PowerShell puro;
# (b) caminhos com mais de 260 letras; (c) apagar conferindo o caminho REAL do arquivo já
# aberto, para que um atalho de pasta (junction) nunca leve a limpeza para fora da pasta.
$script:CodigoNativo = @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using Microsoft.Win32.SafeHandles;

namespace ArrumaPC
{
    public class Entrada
    {
        public static bool UsarAcesso = true;   // config: considerarUltimoAcesso
        public string Caminho; public string Nome; public uint Atributos; public long Tamanho;
        public DateTime Criacao; public DateTime Acesso; public DateTime Escrita;
        public uint Tag;
        // So links de verdade (simbolico ou junction). Nuvem (OneDrive) tem outra etiqueta.
        public bool EhLinkSimples { get { return EhLink && (Tag == 0xA000000C || Tag == 0xA0000003); } }
        public bool EhPasta { get { return (Atributos & 0x10) != 0; } }
        public bool EhLink { get { return (Atributos & 0x400) != 0; } }
        public bool EhSistema { get { return (Atributos & 0x4) != 0; } }
        // Ultimo uso = data mais recente entre escrita, acesso e criacao
        public DateTime UltimoUso
        {
            get { DateTime m = Escrita > Criacao ? Escrita : Criacao; return (UsarAcesso && Acesso > m) ? Acesso : m; }
        }
    }

    public class Medida
    {
        public long Bytes; public int Arquivos; public DateTime UltimoUso = DateTime.MinValue;
        public bool Incompleto; public int MaiorCaminho;
    }

    // Tipo de projeto do config.json
    public class RegraTipo
    {
        public string Nome, Cor; public bool EhPasta, Apagavel;
        public Regex[] Pastas, Arquivos, QualquerPasta, QualquerArquivo; public string[] Extras, Processos;
    }

    // Um projeto achado (com aviso de mudanca para a interface)
    public class Projeto : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;
        bool marcado; string estado = ""; string dono = ""; string tamanhoTexto = ""; string usoTexto = ""; long bytes; DateTime ultimoUso; bool medido = true;
        public string Nome { get; set; } public string Tipo { get; set; } public string Cor { get; set; } public string Caminho { get; set; }
        public bool EhPasta { get; set; } public bool Incompleto { get; set; }
        public int Arquivos { get; set; } public int MaiorCaminho { get; set; } public string[] Extras { get; set; }
        void Avisa(string p) { if (PropertyChanged != null) PropertyChanged(this, new PropertyChangedEventArgs(p)); }
        public bool Marcado { get { return marcado; } set { marcado = value; Avisa("Marcado"); } }
        public string Estado { get { return estado; } set { estado = value; Avisa("Estado"); } }
        // Estes mudam depois que o projeto aparece na lista (a medição roda em segundo plano)
        public string Dono { get { return dono; } set { dono = value; Avisa("Dono"); } }
        public string TamanhoTexto { get { return tamanhoTexto; } set { tamanhoTexto = value; Avisa("TamanhoTexto"); } }
        public string UsoTexto { get { return usoTexto; } set { usoTexto = value; Avisa("UsoTexto"); } }
        public long Bytes { get { return bytes; } set { bytes = value; Avisa("Bytes"); } }
        public DateTime UltimoUso { get { return ultimoUso; } set { ultimoUso = value; Avisa("UltimoUso"); } }
        public bool Medido { get { return medido; } set { medido = value; Avisa("Medido"); } }
    }

    // Busca de projetos, com progresso e cancelamento
    public static class Buscador
    {
        public static volatile bool Cancelar; public static volatile string PastaAtual = ""; public static volatile int Encontrados;
        // Transmissão ao vivo: cada projeto achado também entra nesta fila, que a janela esvazia aos poucos
        public static volatile bool Transmitir; public static volatile int Medidos;
        public static System.Collections.Concurrent.ConcurrentQueue<Projeto> Fila = new System.Collections.Concurrent.ConcurrentQueue<Projeto>();
        public static void Zerar()
        {
            Cancelar = false; Encontrados = 0; Medidos = 0; PastaAtual = "";
            Projeto x; while (Fila.TryDequeue(out x)) { }
        }
        public static Projeto[] Retirar(int max)
        {
            List<Projeto> l = new List<Projeto>(); Projeto x;
            while (l.Count < max && Fila.TryDequeue(out x)) l.Add(x);
            return l.ToArray();
        }
        static void Achou(List<Projeto> r, Projeto p) { r.Add(p); Encontrados++; if (Transmitir) Fila.Enqueue(p); }

        // Mesmo formato do Format-Tamanho do PowerShell
        public static string FormatarTamanho(double b)
        {
            if (b >= 1073741824) return string.Format("{0:N2} GB", b / 1073741824);
            if (b >= 1048576) return string.Format("{0:N1} MB", b / 1048576);
            return string.Format("{0:N0} KB", Math.Ceiling(b / 1024));
        }
        static readonly Regex PerfilRx = new Regex(@"^[A-Za-z]:\\Users\\([^\\]+)", RegexOptions.IgnoreCase);
        static void Textos(Projeto p)
        {
            p.TamanhoTexto = FormatarTamanho(p.Bytes);
            p.UsoTexto = p.UltimoUso > new DateTime(1990, 1, 1) ? p.UltimoUso.ToLocalTime().ToString("dd/MM/yyyy") : "—";
        }
        // Mede depois de achar (pasta inteira, sem seguir links). Arquivos já nascem medidos.
        public static void Medir(Projeto p)
        {
            if (p == null) return;
            if (p.Medido) { Medidos++; return; }
            Medida m = Nativo.Medir(p.Caminho, DateTime.MaxValue, false, true);
            p.Arquivos = m.Arquivos; p.MaiorCaminho = m.MaiorCaminho; p.Incompleto = m.Incompleto;
            p.UltimoUso = m.UltimoUso; p.Bytes = m.Bytes;
            Textos(p);
            if (!Cancelar) p.Medido = true;      // cancelado no meio = medida incompleta, não serve para apagar
            Medidos++;
        }

        // Pasta com cara de programa/jogo instalado: nunca e projeto de aluno
        static readonly Regex Instalacao = new Regex(@"^(unins\d{3}|uninstall.*|unity|unity hub|studio64|blender|photoshop|adobe premiere pro|afterfx|illustrator|indesign|godot.*|unrealeditor)\.exe$|^(UnityPlayer|steam_api(64)?)\.dll$", RegexOptions.IgnoreCase);
        public static bool PareceInstalacao(List<Entrada> l)
        {
            foreach (Entrada e in l) if (!e.EhPasta && Instalacao.IsMatch(e.Nome)) return true;
            return false;
        }
        public static bool Proibido(string caminho, Regex[] nomes, Regex[] caminhos)
        {
            string[] p = caminho.Split('\\');
            for (int i = 1; i < p.Length; i++)
            {
                foreach (Regex r in nomes) if (r.IsMatch(p[i])) return true;
                string ate = string.Join("\\", p, 0, i + 1);
                foreach (Regex r in caminhos) if (r.IsMatch(ate)) return true;
            }
            return false;
        }

        public static List<Projeto> Procurar(string raiz, RegraTipo[] regras, Regex[] nomes, Regex[] caminhos, string[] naoUnidade, DateTime limite, bool pararNoRecente)
        {
            return Procurar(raiz, regras, nomes, caminhos, naoUnidade, limite, pararNoRecente, true);
        }
        // medir = false: só ACHA (rápido). O tamanho vem depois, com Medir(projeto).
        public static List<Projeto> Procurar(string raiz, RegraTipo[] regras, Regex[] nomes, Regex[] caminhos, string[] naoUnidade, DateTime limite, bool pararNoRecente, bool medir)
        {
            List<Projeto> r = new List<Projeto>();
            HashSet<string> nao = new HashSet<string>(naoUnidade, StringComparer.OrdinalIgnoreCase);
            Stack<string> pilha = new Stack<string>(); pilha.Push(raiz);
            while (pilha.Count > 0 && !Cancelar)
            {
                string dir = pilha.Pop(); PastaAtual = dir;
                List<Entrada> l;
                try { l = Nativo.Listar(dir); } catch { continue; }
                if (PareceInstalacao(l) && !nao.Contains(dir) && dir != raiz) continue;
                if (dir != raiz && !nao.Contains(dir))
                {
                    RegraTipo t = Nativo.Detectar(l, regras);
                    if (t != null) { if (t.Apagavel) Achou(r, medir ? Pasta(dir, t, limite, pararNoRecente) : PastaSemMedir(dir, t)); continue; }
                }
                foreach (Entrada e in l)
                {
                    if (e.EhLink || (e.EhSistema && dir != raiz && !e.EhPasta)) continue;
                    if (e.EhPasta)
                    {
                        bool pula = false;
                        foreach (Regex x in nomes) if (x.IsMatch(e.Nome)) { pula = true; break; }
                        if (!pula) foreach (Regex x in caminhos) if (x.IsMatch(e.Caminho)) { pula = true; break; }
                        if (!pula) pilha.Push(e.Caminho);
                        continue;
                    }
                    RegraTipo f = Nativo.DetectarArquivo(e.Nome, regras);
                    if (f == null || !f.Apagavel) continue;
                    Projeto a = Arquivo(e, l, f);
                    if (!medir) { Textos(a); a.Dono = DonoRapido(a.Caminho); }
                    Achou(r, a);
                }
            }
            return r;
        }
        public static Projeto Pasta(string dir, RegraTipo t, DateTime limite, bool parar)
        {
            Medida m = Nativo.Medir(dir, limite, parar, true);
            Projeto p = new Projeto();
            p.Nome = Path.GetFileName(dir); p.Tipo = t.Nome; p.Cor = t.Cor; p.Caminho = dir; p.EhPasta = true; p.Bytes = m.Bytes;
            p.UltimoUso = m.UltimoUso; p.Incompleto = m.Incompleto; p.Arquivos = m.Arquivos; p.MaiorCaminho = m.MaiorCaminho; p.Extras = new string[0];
            return p;
        }
        public static Projeto PastaSemMedir(string dir, RegraTipo t)
        {
            Projeto p = new Projeto();
            p.Nome = Path.GetFileName(dir); p.Tipo = t.Nome; p.Cor = t.Cor; p.Caminho = dir; p.EhPasta = true; p.Extras = new string[0];
            p.Medido = false; p.Incompleto = true; p.TamanhoTexto = "calculando…"; p.UsoTexto = "…"; p.Dono = DonoRapido(dir);
            return p;
        }
        // Dono pelo caminho (C:\Users\Fulano\...). Fora disso, "…" até o PowerShell descobrir.
        public static string DonoRapido(string c)
        {
            Match m = PerfilRx.Match(c);
            return m.Success ? m.Groups[1].Value : "…";
        }
        public static Projeto Arquivo(Entrada e, List<Entrada> irmaos, RegraTipo t)
        {
            Projeto p = new Projeto();
            p.Nome = e.Nome; p.Tipo = t.Nome; p.Cor = t.Cor; p.Caminho = e.Caminho; p.Bytes = e.Tamanho; p.UltimoUso = e.UltimoUso;
            p.Arquivos = 1; p.MaiorCaminho = e.Caminho.Length;
            List<string> ex = new List<string>();
            foreach (string s in t.Extras)
                foreach (Entrada i in irmaos)
                    if (!i.EhPasta && !i.EhLink && i.Nome.Equals(e.Nome + s, StringComparison.OrdinalIgnoreCase))
                    { ex.Add(i.Caminho); p.Bytes += i.Tamanho; if (i.UltimoUso > p.UltimoUso) p.UltimoUso = i.UltimoUso; }
            p.Extras = ex.ToArray();
            return p;
        }
    }

    // Restart Manager: quem esta com estes arquivos abertos?
    public static class Reinicio
    {
        [StructLayout(LayoutKind.Sequential)] struct UNICO { public int Pid; public uint lo, hi; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct INFO
        {
            public UNICO P; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string App;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string Svc;
            public int Tipo; public uint Estado; public uint Sessao; [MarshalAs(UnmanagedType.Bool)] public bool R;
        }
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] static extern int RmStartSession(out uint h, int f, StringBuilder k);
        [DllImport("rstrtmgr.dll")] static extern int RmEndSession(uint h);
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        static extern int RmRegisterResources(uint h, uint n, string[] arq, uint na, IntPtr apps, uint ns, string[] svc);
        [DllImport("rstrtmgr.dll")] static extern int RmGetList(uint h, out uint precisa, ref uint n, [In, Out] INFO[] i, ref uint motivo);

        public static int[] Processos(string[] arquivos)
        {
            HashSet<int> r = new HashSet<int>();
            for (int ini = 0; ini < arquivos.Length; ini += 500)
            {
                string[] lote = new string[Math.Min(500, arquivos.Length - ini)]; Array.Copy(arquivos, ini, lote, 0, lote.Length);
                uint h; StringBuilder k = new StringBuilder(64);
                if (RmStartSession(out h, 0, k) != 0) continue;
                try
                {
                    if (RmRegisterResources(h, (uint)lote.Length, lote, 0, IntPtr.Zero, 0, null) != 0) continue;
                    uint precisa, n = 0, motivo = 0;
                    if (RmGetList(h, out precisa, ref n, null, ref motivo) != 234 || precisa == 0) continue;
                    n = precisa + 8; INFO[] info = new INFO[n];
                    if (RmGetList(h, out precisa, ref n, info, ref motivo) == 0) for (int q = 0; q < n; q++) r.Add(info[q].P.Pid);
                }
                finally { RmEndSession(h); }
            }
            int[] s = new int[r.Count]; r.CopyTo(s); return s;
        }
    }

    // Reparo rapido: teclado e acessibilidade
    public static class Teclado
    {
        [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
        [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
        [StructLayout(LayoutKind.Sequential)] public struct AC { public uint cb, flags, a, b, c, d; }
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(uint a, uint n, ref AC p, uint f);
        static readonly byte[] Mods = { 0x10, 0x11, 0x12, 0x5B, 0x5C, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5 };
        public static int Presas() { int n = 0; foreach (byte k in Mods) if ((GetAsyncKeyState(k) & 0x8000) != 0) n++; return n; }
        public static void Soltar() { foreach (byte k in Mods) keybd_event(k, 0, (uint)(2 | ((k == 0x5B || k == 0x5C || k == 0xA3 || k == 0xA5) ? 1 : 0)), UIntPtr.Zero); }
        // qual: 0 = aderencia, 1 = filtragem, 2 = alternancia
        static uint Get(int q) { return q == 0 ? 0x3Au : q == 1 ? 0x32u : 0x34u; }
        static AC Novo(int q) { AC a = new AC(); a.cb = q == 1 ? 24u : 8u; return a; }
        public static uint Flags(int q) { AC a = Novo(q); return SystemParametersInfo(Get(q), a.cb, ref a, 0) ? a.flags : 0; }
        // desliga o recurso (bit 1) e o atalho dele (bit 4)
        public static bool Desligar(int q)
        {
            AC a = Novo(q); if (!SystemParametersInfo(Get(q), a.cb, ref a, 0)) return false;
            a.flags &= ~5u; return SystemParametersInfo(Get(q) + 1, a.cb, ref a, 3);
        }
    }

    // Um app da lista (com aviso de mudanca para a interface)
    public class App : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;
        bool marcado;
        public string Id { get; set; } public string Nome { get; set; } public string Detalhe { get; set; }
        public string Escopo { get; set; } public string TamanhoTexto { get; set; } public string Inicial { get; set; }
        public string Dica { get; set; } public long Bytes { get; set; } public bool Pode { get; set; } public bool Silencioso { get; set; }
        public bool Marcado
        {
            get { return marcado; }
            set { marcado = value; if (PropertyChanged != null) PropertyChanged(this, new PropertyChangedEventArgs("Marcado")); }
        }
    }

    public class Limpeza { public int Removidos; public long Bytes; public int Pulados; public int Recentes; }

    public static class Nativo
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct WIN32_FIND_DATA
        {
            public uint dwFileAttributes;
            public uint cLo, cHi, aLo, aHi, wLo, wHi;
            public uint nFileSizeHigh, nFileSizeLow, r0, r1;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string cFileName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 14)] public string cAlternate;
        }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr FindFirstFileExW(string n, int nivel, out WIN32_FIND_DATA d, int op, IntPtr f, int flags);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool FindNextFileW(IntPtr h, out WIN32_FIND_DATA d);
        [DllImport("kernel32.dll")] static extern bool FindClose(IntPtr h);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern SafeFileHandle CreateFileW(string n, uint acesso, uint share, IntPtr sa, uint disp, uint flags, IntPtr t);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern uint GetFinalPathNameByHandleW(SafeFileHandle h, StringBuilder sb, uint cb, uint flags);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool SetFileInformationByHandle(SafeFileHandle h, int classe, IntPtr info, uint tam);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandle(SafeFileHandle h, out BHFI info);
        [StructLayout(LayoutKind.Sequential)]
        struct BHFI { public uint Attr, a, b, c, d, e, f, g, h, i, j, k, l; }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern bool GetVolumeNameForVolumeMountPointW(string raiz, StringBuilder sb, int n);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct SHFILEOPSTRUCT
        {
            public IntPtr hwnd; public uint wFunc;
            [MarshalAs(UnmanagedType.LPWStr)] public string pFrom;
            [MarshalAs(UnmanagedType.LPWStr)] public string pTo;
            public ushort fFlags; public int fAbortado; public IntPtr hMap;
            [MarshalAs(UnmanagedType.LPWStr)] public string titulo;
        }
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        static extern int SHFileOperationW(ref SHFILEOPSTRUCT op);
        [DllImport("shell32.dll")]
        static extern int SHGetKnownFolderPath(ref Guid id, uint flags, IntPtr token, out IntPtr p);
        [DllImport("shell32.dll")]
        public static extern void SHChangeNotify(int ev, uint flags, IntPtr a, IntPtr b);

        static string Longo(string p) { return p.StartsWith(@"\\") ? p : @"\\?\" + p; }
        static DateTime Data(uint lo, uint hi)
        {
            try { return DateTime.FromFileTimeUtc(((long)hi << 32) | lo); }
            catch { return DateTime.MaxValue; }   // data invalida = trata como recente
        }
        static Entrada Criar(string caminho, WIN32_FIND_DATA d)
        {
            Entrada x = new Entrada();
            x.Nome = d.cFileName; x.Caminho = caminho; x.Atributos = d.dwFileAttributes;
            x.Tag = d.r0; x.Tamanho = ((long)d.nFileSizeHigh << 32) | d.nFileSizeLow;
            x.Criacao = Data(d.cLo, d.cHi); x.Acesso = Data(d.aLo, d.aHi); x.Escrita = Data(d.wLo, d.wHi);
            return x;
        }

        public static string PastaConhecida(string guid)
        {
            Guid g = new Guid(guid); IntPtr p;
            if (SHGetKnownFolderPath(ref g, 0, IntPtr.Zero, out p) != 0) return "";
            try { return Marshal.PtrToStringUni(p); } finally { Marshal.FreeCoTaskMem(p); }
        }

        public static List<Entrada> Listar(string pasta)
        {
            List<Entrada> r = new List<Entrada>();
            string b = pasta.TrimEnd('\\');
            WIN32_FIND_DATA d;
            IntPtr h = FindFirstFileExW(Longo(b) + @"\*", 1, out d, 0, IntPtr.Zero, 2);
            if (h == new IntPtr(-1))
            {
                int e = Marshal.GetLastWin32Error();
                if (e == 2 || e == 18) return r;
                throw new Win32Exception(e);
            }
            try
            {
                while (true)
                {
                    if (d.cFileName != "." && d.cFileName != "..") r.Add(Criar(b + "\\" + d.cFileName, d));
                    if (FindNextFileW(h, out d)) continue;
                    int fim = Marshal.GetLastWin32Error();
                    if (fim != 18) throw new Win32Exception(fim);
                    break;
                }
            }
            finally { FindClose(h); }
            return r;
        }

        // Um unico arquivo/pasta (null se nao existir)
        public static Entrada Ver(string caminho)
        {
            WIN32_FIND_DATA d;
            IntPtr h = FindFirstFileExW(Longo(caminho), 1, out d, 0, IntPtr.Zero, 0);
            if (h == new IntPtr(-1)) return null;
            FindClose(h);
            return Criar(caminho, d);
        }

        // Mede uma pasta inteira sem seguir links. Para cedo se achar algo usado a partir de "limite".
        public static Medida Medir(string pasta, DateTime limiteUtc, bool pararNoRecente) { return Medir(pasta, limiteUtc, pararNoRecente, false); }
        public static Medida Medir(string pasta, DateTime limiteUtc, bool pararNoRecente, bool cancelavel)
        {
            Medida m = new Medida();
            Stack<string> pilha = new Stack<string>(); pilha.Push(pasta);
            while (pilha.Count > 0)
            {
                if (cancelavel && Buscador.Cancelar) { m.Incompleto = true; return m; }
                List<Entrada> l;
                try { l = Listar(pilha.Pop()); } catch { m.Incompleto = true; continue; }
                foreach (Entrada e in l)
                {
                    if (e.Caminho.Length > m.MaiorCaminho) m.MaiorCaminho = e.Caminho.Length;
                    if (e.EhLink) { m.Incompleto = true; continue; }
                    if (e.EhPasta) { pilha.Push(e.Caminho); continue; }
                    m.Arquivos++; m.Bytes += e.Tamanho;
                    if (e.UltimoUso > m.UltimoUso) m.UltimoUso = e.UltimoUso;
                    if (pararNoRecente && e.UltimoUso >= limiteUtc) return m;
                }
            }
            return m;
        }

        public static Regex Padrao(string curinga)
        {
            return new Regex("^" + Regex.Escape(curinga).Replace("\\*", ".*").Replace("\\?", ".") + "$",
                             RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
        }

        static bool Tem(List<Entrada> l, Regex r, bool pasta)
        {
            foreach (Entrada e in l) if (e.EhPasta == pasta && r.IsMatch(e.Nome)) return true;
            return false;
        }
        static bool Algum(List<Entrada> l, Regex[] rs, bool pasta)
        {
            if (rs.Length == 0) return true;
            foreach (Regex r in rs) if (Tem(l, r, pasta)) return true;
            return false;
        }
        // A pasta (pelo conteudo) e um projeto? Devolve a primeira regra que combina.
        public static RegraTipo Detectar(List<Entrada> l, RegraTipo[] regras)
        {
            foreach (RegraTipo t in regras)
            {
                if (!t.EhPasta || t.Pastas.Length + t.Arquivos.Length + t.QualquerPasta.Length + t.QualquerArquivo.Length == 0) continue;
                bool ok = true;
                foreach (Regex r in t.Pastas) if (!Tem(l, r, true)) { ok = false; break; }
                if (ok) foreach (Regex r in t.Arquivos) if (!Tem(l, r, false)) { ok = false; break; }
                if (ok && Algum(l, t.QualquerPasta, true) && Algum(l, t.QualquerArquivo, false)) return t;
            }
            return null;
        }
        public static RegraTipo DetectarArquivo(string nome, RegraTipo[] regras)
        {
            foreach (RegraTipo t in regras)
            {
                if (t.EhPasta) continue;
                foreach (Regex r in t.Arquivos) if (r.IsMatch(nome)) return t;
            }
            return null;
        }
        // Arquivo e "acompanhante" de um projeto-arquivo? (ex.: cena.blend1)
        public static bool EhAcompanhante(string nome, RegraTipo[] regras)
        {
            foreach (RegraTipo t in regras)
                foreach (string x in t.Extras)
                    if (!t.EhPasta && x.Length > 0 && nome.EndsWith(x, StringComparison.OrdinalIgnoreCase) && DetectarArquivo(nome.Substring(0, nome.Length - x.Length), regras) != null) return true;
            return false;
        }
        // A pasta e um projeto, ou contem algum projeto ate certa profundidade?
        public static bool ContemProjeto(string pasta, RegraTipo[] regras, int prof)
        {
            List<Entrada> l;
            try { l = Listar(pasta); } catch { return true; }   // na duvida, protege
            if (Detectar(l, regras) != null) return true;
            foreach (Entrada e in l) if (!e.EhPasta && DetectarArquivo(e.Nome, regras) != null) return true;
            if (prof <= 0) return false;
            foreach (Entrada e in l)
                if (e.EhPasta && !e.EhLink && ContemProjeto(e.Caminho, regras, prof - 1)) return true;
            return false;
        }
        // ---------- abertura verificada ----------
        static string Final(SafeFileHandle h)
        {
            StringBuilder sb = new StringBuilder(33000);
            uint n = GetFinalPathNameByHandleW(h, sb, (uint)sb.Capacity, 0);
            if (n == 0 || n >= sb.Capacity) return null;
            string s = sb.ToString();
            if (s.StartsWith(@"\\?\UNC\")) return @"\\" + s.Substring(8);
            return s.StartsWith(@"\\?\") ? s.Substring(4) : s;
        }
        static SafeFileHandle Abrir(string p, uint acesso)
        {
            // 0x02000000 = permite pasta; 0x00200000 = abre o proprio link, nunca o destino
            return CreateFileW(Longo(p), acesso, 7, IntPtr.Zero, 3, 0x02200000, IntPtr.Zero);
        }
        static bool HandleConfere(SafeFileHandle h, string p)
        {
            BHFI i;
            if (h.IsInvalid || !GetFileInformationByHandle(h, out i) || (i.Attr & 0x400) != 0) return false;
            string f = Final(h);
            return f != null && f.Equals(p, StringComparison.OrdinalIgnoreCase);
        }
        // Caminho real (resolve nomes curtos e links no meio do caminho). null se falhar.
        public static string CaminhoReal(string p)
        {
            using (SafeFileHandle h = Abrir(p, 0x80)) { return h.IsInvalid ? null : Final(h); }
        }
        public static bool Dentro(string p, string raiz)
        {
            if (string.IsNullOrEmpty(p) || string.IsNullOrEmpty(raiz)) return false;
            string r = raiz.TrimEnd('\\') + "\\";
            return p.Length > r.Length && p.StartsWith(r, StringComparison.OrdinalIgnoreCase);
        }
        // O item existe, esta de verdade dentro da raiz e nao e link?
        public static bool Confere(string p, string raiz)
        {
            if (!Dentro(p, raiz)) return false;
            using (SafeFileHandle h = Abrir(p, 0x80)) { return HandleConfere(h, p); }
        }
        static bool ApagarUm(string p, string raiz) { return ApagarUm(p, raiz, false); }
        static bool ApagarUm(string p, string raiz, bool link)
        {
            if (!Dentro(p, raiz)) return false;
            using (SafeFileHandle h = Abrir(p, 0x00010080))   // DELETE | READ_ATTRIBUTES
            {
                if (link)
                {
                    // Aberto como link: apaga o proprio link, nunca o destino
                    string q = h.IsInvalid ? null : Final(h);
                    if (q == null || !q.Equals(p, StringComparison.OrdinalIgnoreCase)) return false;
                }
                else if (!HandleConfere(h, p)) return false;
                IntPtr b = Marshal.AllocHGlobal(4);
                try
                {
                    Marshal.WriteInt32(b, 0x11);              // DELETE | IGNORE_READONLY (Win10 1809+)
                    if (SetFileInformationByHandle(h, 21, b, 4)) return true;
                    Marshal.WriteInt32(b, 1);
                    return SetFileInformationByHandle(h, 4, b, 1);
                }
                finally { Marshal.FreeHGlobal(b); }
            }
        }

        // Apaga de vez. Arquivos com data >= corte ficam. Em uso = pulado, sem erro.
        public static bool Apagar(Entrada e, string raiz, DateTime corteUtc, Limpeza r, bool simular) { return Apagar(e, raiz, corteUtc, r, simular, false); }
        public static bool Apagar(Entrada e, string raiz, DateTime corteUtc, Limpeza r, bool simular, bool comLinks)
        {
            if (e != null && comLinks && e.EhLinkSimples) { if (ApagarUm(e.Caminho, raiz, true)) return true; r.Pulados++; return false; }
            if (e == null || e.EhLink) { r.Pulados++; return false; }
            if (!e.EhPasta)
            {
                DateTime d = e.Escrita > e.Criacao ? e.Escrita : e.Criacao;
                if (d >= corteUtc) { r.Recentes++; return false; }
                if (!simular && !ApagarUm(e.Caminho, raiz)) { r.Pulados++; return false; }
                r.Removidos++; r.Bytes += e.Tamanho; return true;
            }
            List<Entrada> l;
            try { l = Listar(e.Caminho); } catch { r.Pulados++; return false; }
            bool tudo = true;
            foreach (Entrada x in l) if (!Apagar(x, raiz, corteUtc, r, simular, comLinks)) tudo = false;
            if (!tudo || e.Criacao >= corteUtc) return false;
            if (simular) return true;
            return ApagarUm(e.Caminho, raiz);
        }

        // Le um arquivo pequeno so se ele for exatamente este caminho e nao for link
        public static string LerVerificado(string p, int max)
        {
            using (SafeFileHandle h = Abrir(p, 0x80000000))
            {
                if (!HandleConfere(h, p)) return null;
                using (FileStream f = new FileStream(h, FileAccess.Read, 4096, false))
                {
                    if (f.Length > max) return null;
                    byte[] b = new byte[(int)f.Length]; int n = 0;
                    while (n < b.Length) { int k = f.Read(b, n, b.Length - n); if (k <= 0) break; n += k; }
                    return new UTF8Encoding(false).GetString(b, 0, n).TrimStart('\uFEFF');
                }
            }
        }
        // Ate "max" arquivos de uma pasta, sem seguir links
        public static List<string> Arquivos(string pasta, int max)
        {
            List<string> r = new List<string>(); Queue<string> fila = new Queue<string>(); fila.Enqueue(pasta);
            while (fila.Count > 0 && r.Count < max)
            {
                List<Entrada> l;
                try { l = Listar(fila.Dequeue()); } catch { continue; }
                foreach (Entrada e in l)
                {
                    if (e.EhLink) continue;
                    if (e.EhPasta) fila.Enqueue(e.Caminho); else if (r.Count < max) r.Add(e.Caminho);
                }
            }
            return r;
        }

        // Remove uma pasta SO se estiver vazia (o Windows recusa se houver algo dentro)
        public static bool ApagarPastaVazia(string p, string raiz)
        {
            try { if (Listar(p).Count > 0) return false; } catch { return false; }
            return ApagarUm(p, raiz);
        }

        // Move (renomeia) pelo proprio arquivo aberto. Usado na quarentena.
        public static bool MoverVerificado(string p, string raiz, string destino)
        {
            if (!Dentro(p, raiz) || IntPtr.Size != 8) return false;
            using (SafeFileHandle h = Abrir(p, 0x00010080))
            {
                if (!HandleConfere(h, p)) return false;
                byte[] n = Encoding.Unicode.GetBytes(@"\\?\" + destino);
                int tam = 20 + n.Length + 2;
                IntPtr b = Marshal.AllocHGlobal(tam + 8);
                try
                {
                    for (int k = 0; k < tam + 8; k++) Marshal.WriteByte(b, k, 0);
                    Marshal.WriteInt32(b, 16, n.Length);
                    Marshal.Copy(n, 0, IntPtr.Add(b, 20), n.Length);
                    return SetFileInformationByHandle(h, 3, b, (uint)tam);
                }
                finally { Marshal.FreeHGlobal(b); }
            }
        }

        public static string GuidDoVolume(string raizDisco)
        {
            StringBuilder sb = new StringBuilder(100);
            return GetVolumeNameForVolumeMountPointW(raizDisco, sb, 100) ? sb.ToString() : "";
        }

        // Lixeira, sem NENHUMA janela: SILENT|NOCONFIRMATION|ALLOWUNDO|NOERRORUI.
        // Quem chama deve conferir antes se o item cabe (senao o Windows apagaria de vez).
        public static bool Reciclar(string p)
        {
            if (IntPtr.Size != 8) return false;
            SHFILEOPSTRUCT o = new SHFILEOPSTRUCT();
            o.wFunc = 3; o.pFrom = p + "\0\0"; o.fFlags = 0x4 | 0x10 | 0x40 | 0x400;
            int r = SHFileOperationW(ref o);
            return r == 0 && o.fAbortado == 0 && Ver(p) == null;
        }
    }

    // ================= Icones da area de trabalho (API do Explorer) =================
    [StructLayout(LayoutKind.Sequential)] public struct PONTO { public int X; public int Y; }
    [StructLayout(LayoutKind.Sequential)] public struct RET { public int L, T, R, B; }

    [ComImport, Guid("85CB6900-4D95-11CF-960C-0080C7F4EE85"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
    interface IShellWindows
    {
        int Count { get; }
        [return: MarshalAs(UnmanagedType.IDispatch)] object Item([MarshalAs(UnmanagedType.Struct)] object i);
        [return: MarshalAs(UnmanagedType.IUnknown)] object NewEnum();
        void Register([MarshalAs(UnmanagedType.IDispatch)] object o, int h, int c, out int k);
        void RegisterPending(int t, [In] ref object a, [In] ref object b, int c, out int k);
        void Revoke(int k);
        void OnNavigate(int k, [In] ref object a);
        void OnActivated(int k, [MarshalAs(UnmanagedType.VariantBool)] bool b);
        [return: MarshalAs(UnmanagedType.IDispatch)]
        object FindWindowSW([In] ref object loc, [In] ref object raiz, int classe, out int hwnd, int op);
    }
    [ComImport, Guid("6D5140C1-7436-11CE-8034-00AA006009FA"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IServicos
    {
        void QueryService(ref Guid sid, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object o);
    }
    [ComImport, Guid("000214E2-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellBrowser
    {
        void GetWindow(out IntPtr h); void ContextSensitiveHelp(int f);
        void m1(); void m2(); void m3(); void m4(); void m5(); void m6(); void m7(); void m8(); void m9(); void m10();
        void QueryActiveShellView([MarshalAs(UnmanagedType.IUnknown)] out object v);
    }
    [ComImport, Guid("000214E3-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellView
    {
        void GetWindow(out IntPtr h); void ContextSensitiveHelp(int f);
        void TranslateAccelerator(IntPtr m); void EnableModeless(int f); void UIActivate(uint s);
        void Refresh();
    }
    [ComImport, Guid("1AF3A467-214F-4298-908E-06B03E0B39F9"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFolderView2
    {
        void GetCurrentViewMode(out uint m); void SetCurrentViewMode(uint m);
        void GetFolder(ref Guid iid, out IntPtr o);
        void Item(int i, out IntPtr pidl);
        void ItemCount(uint f, out int n);
        void Items(uint f, ref Guid iid, out IntPtr o);
        void GetSelectionMarkedItem(out int i); void GetFocusedItem(out int i);
        void GetItemPosition(IntPtr pidl, out PONTO p);
        void GetSpacing(ref PONTO p); void GetDefaultSpacing(out PONTO p);
        [PreserveSig] int GetAutoArrange();
        void SelectItem(int i, uint f);
        void SelectAndPositionItems(uint n, [MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] IntPtr[] a,
                                    [MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] PONTO[] p, uint f);
        void SetGroupBy(IntPtr k, int a); void GetGroupBy(IntPtr k, IntPtr a);
        void SetViewProperty(IntPtr a, IntPtr b, IntPtr c); void GetViewProperty(IntPtr a, IntPtr b, IntPtr c);
        void SetTileViewProperties(IntPtr a, IntPtr b); void SetExtendedTileViewProperties(IntPtr a, IntPtr b);
        void SetText(int t, IntPtr s);
        void SetCurrentFolderFlags(uint mascara, uint flags);
        void GetCurrentFolderFlags(out uint flags);
    }

    public class Icone { public string Nome; public int X; public int Y; }

    public static class AreaTrabalho
    {
        [DllImport("shell32.dll")]
        static extern int SHGetNameFromIDList(IntPtr pidl, uint tipo, out IntPtr nome);
        [DllImport("user32.dll")] static extern bool ScreenToClient(IntPtr h, ref PONTO p);
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint b, ref RET r, uint c);
        [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);

        static IFolderView2 Vista(out IntPtr hwnd)
        {
            object win = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("9BA05972-F6A8-11CF-A442-00A0C90A8F39")));
            object loc = 0, raiz = null; int h;
            object disp = ((IShellWindows)win).FindWindowSW(ref loc, ref raiz, 8, out h, 1);
            if (disp == null) throw new InvalidOperationException("area de trabalho do Explorer nao encontrada");
            Guid sid = new Guid("4C96BE40-915C-11CF-99D3-00AA004AE837");
            Guid iid = new Guid("000214E2-0000-0000-C000-000000000046");
            object b, v;
            ((IServicos)disp).QueryService(ref sid, ref iid, out b);
            ((IShellBrowser)b).QueryActiveShellView(out v);
            ((IShellView)v).GetWindow(out hwnd);
            return (IFolderView2)v;
        }
        static string Nome(IntPtr pidl)
        {
            IntPtr s;
            if (SHGetNameFromIDList(pidl, 0x80028000, out s) != 0) return "";
            try { return Marshal.PtrToStringUni(s); } finally { Marshal.FreeCoTaskMem(s); }
        }
        public static uint Flags() { IntPtr h; uint f; Vista(out h).GetCurrentFolderFlags(out f); return f; }
        public static void Atualizar() { IntPtr h; object v = Vista(out h); ((IShellView)v).Refresh(); }
        public static List<Icone> Listar()
        {
            List<Icone> r = new List<Icone>(); IntPtr h; IFolderView2 v = Vista(out h); int n;
            v.ItemCount(2, out n);
            for (int i = 0; i < n; i++)
            {
                IntPtr p; v.Item(i, out p);
                try
                {
                    PONTO pt; v.GetItemPosition(p, out pt);
                    Icone c = new Icone(); c.Nome = Nome(p); c.X = pt.X; c.Y = pt.Y; r.Add(c);
                }
                finally { Marshal.FreeCoTaskMem(p); }
            }
            return r;
        }
        // Grade da area de trabalho (colunas, linhas), origem e espacamento
        static IFolderView2 Medidas(out PONTO o, out PONTO esp, out int colunas, out int linhas)
        {
            try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch { }
            IntPtr hwnd; IFolderView2 v = Vista(out hwnd);
            esp = new PONTO(); v.GetSpacing(ref esp);
            if (esp.X < 20 || esp.Y < 20) throw new InvalidOperationException("espacamento invalido");
            RET wa = new RET(); SystemParametersInfo(0x30, 0, ref wa, 0);
            o = new PONTO(); o.X = wa.L; o.Y = wa.T; ScreenToClient(hwnd, ref o);
            colunas = Math.Max(2, (wa.R - wa.L) / esp.X); linhas = Math.Max(1, (wa.B - wa.T) / esp.Y);
            return v;
        }
        public static int[] Grade() { PONTO o, e; int c, l; Medidas(out o, out e, out c, out l); return new int[] { c, l }; }
        // Celula (X = coluna, Y = linha) de cada icone
        public static List<Icone> Celulas()
        {
            PONTO o, e; int c, l; Medidas(out o, out e, out c, out l);
            List<Icone> r = Listar();
            foreach (Icone i in r) { i.X = (int)Math.Round((i.X - o.X) / (double)e.X); i.Y = (int)Math.Round((i.Y - o.Y) / (double)e.Y); }
            return r;
        }
        // nomes: completos. Livre: cada um na sua celula (col < 0 = proxima livre); o resto vai para o lado direito.
        // auto = true: em ordem no canto esquerdo, o resto em seguida, e liga "organizar automaticamente".
        public static List<Icone> Posicionar(string[] nomes, int[] col, int[] lin, bool auto, bool simular)
        {
            PONTO o, e; int colunas, linhas; IFolderView2 v = Medidas(out o, out e, out colunas, out linhas);
            if (!simular) v.SetCurrentFolderFlags(0x5, 0x4);
            int total; v.ItemCount(2, out total);
            List<IntPtr> todos = new List<IntPtr>(); List<IntPtr> pidls = new List<IntPtr>(); List<PONTO> pos = new List<PONTO>(); List<Icone> saida = new List<Icone>();
            List<KeyValuePair<string, IntPtr>> resto = new List<KeyValuePair<string, IntPtr>>();
            IntPtr[] achados = new IntPtr[nomes.Length]; HashSet<int> usadas = new HashSet<int>();
            try
            {
                for (int i = 0; i < total; i++)
                {
                    IntPtr p; v.Item(i, out p); todos.Add(p); string n = Nome(p); int k = -1;
                    for (int j = 0; j < nomes.Length; j++) if (n.Equals(nomes[j], StringComparison.OrdinalIgnoreCase)) k = j;
                    if (k >= 0) achados[k] = p; else resto.Add(new KeyValuePair<string, IntPtr>(n, p));
                }
                resto.Sort(delegate(KeyValuePair<string, IntPtr> a, KeyValuePair<string, IntPtr> b) { return string.Compare(a.Key, b.Key, StringComparison.CurrentCultureIgnoreCase); });
                int[] cel = new int[nomes.Length];
                for (int j = 0; j < nomes.Length; j++)
                {
                    cel[j] = -1;
                    if (auto || achados[j] == IntPtr.Zero || col[j] < 0) continue;
                    int q = Math.Min(col[j], colunas - 1) * linhas + Math.Min(lin[j], linhas - 1);
                    if (usadas.Add(q)) cel[j] = q;
                }
                int prox = 0;
                for (int j = 0; j < nomes.Length; j++)
                {
                    if (achados[j] == IntPtr.Zero) continue;
                    if (cel[j] < 0) { while (usadas.Contains(prox)) prox++; cel[j] = prox; usadas.Add(prox); }
                    Juntar(achados[j], nomes[j], cel[j], linhas, o, e, pidls, pos, saida);
                }
                int dir = colunas - 1, d = 0;
                foreach (KeyValuePair<string, IntPtr> r in resto)
                {
                    int q;
                    if (auto) { while (usadas.Contains(prox)) prox++; q = prox; }
                    else
                    {
                        do { q = (dir - d / linhas) * linhas + d % linhas; d++; } while (q >= 0 && usadas.Contains(q));
                        if (q < 0) break;          // tela cheia: deixa onde esta
                    }
                    usadas.Add(q);
                    Juntar(r.Value, r.Key, q, linhas, o, e, pidls, pos, saida);
                }
                if (!simular && pidls.Count > 0)
                {
                    v.SelectAndPositionItems((uint)pidls.Count, pidls.ToArray(), pos.ToArray(), 0x80);
                    if (auto) v.SetCurrentFolderFlags(0x5, 0x5);
                }
                return saida;
            }
            finally { foreach (IntPtr p in todos) Marshal.FreeCoTaskMem(p); }
        }
        static void Juntar(IntPtr p, string nome, int cel, int linhas, PONTO o, PONTO e, List<IntPtr> pidls, List<PONTO> pos, List<Icone> saida)
        {
            PONTO q = new PONTO(); q.X = o.X + (cel / linhas) * e.X; q.Y = o.Y + (cel % linhas) * e.Y;
            pidls.Add(p); pos.Add(q);
            Icone ic = new Icone(); ic.Nome = nome; ic.X = cel / linhas; ic.Y = cel % linhas; saida.Add(ic);
        }
        // topo: nomes completos, na ordem, no canto superior esquerdo.
        // Todo o resto (projetos mantidos etc.) vai para o canto direito.
        // Devolve o destino de cada icone; com simular=true nao mexe em nada.
        public static List<Icone> Organizar(string[] topo, bool cantoInferior, bool simular)
        {
            try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch { }
            IntPtr hwnd; IFolderView2 v = Vista(out hwnd);
            // desliga AutoOrganizar (0x1), liga Alinhar a grade (0x4)
            if (!simular) v.SetCurrentFolderFlags(0x5, 0x4);
            PONTO esp = new PONTO(); v.GetSpacing(ref esp);
            if (esp.X < 20 || esp.Y < 20) throw new InvalidOperationException("espacamento invalido");
            RET wa = new RET(); SystemParametersInfo(0x30, 0, ref wa, 0);
            PONTO o = new PONTO(); o.X = wa.L; o.Y = wa.T; ScreenToClient(hwnd, ref o);
            int colunas = Math.Max(2, (wa.R - wa.L) / esp.X), linhas = Math.Max(1, (wa.B - wa.T) / esp.Y);
            int total; v.ItemCount(2, out total);
            List<IntPtr> pidls = new List<IntPtr>(); List<PONTO> pos = new List<PONTO>(); List<Icone> saida = new List<Icone>();
            List<KeyValuePair<string, IntPtr>> resto = new List<KeyValuePair<string, IntPtr>>();
            List<IntPtr> todos = new List<IntPtr>();
            IntPtr[] achados = new IntPtr[topo.Length];
            try
            {
                for (int i = 0; i < total; i++)
                {
                    IntPtr p; v.Item(i, out p); todos.Add(p);
                    string n = Nome(p); int k = -1;
                    for (int j = 0; j < topo.Length; j++)
                        if (n.Equals(topo[j], StringComparison.OrdinalIgnoreCase)) k = j;
                    if (k >= 0) achados[k] = p; else resto.Add(new KeyValuePair<string, IntPtr>(n, p));
                }
                int c = 0;
                for (int j = 0; j < achados.Length; j++)
                {
                    if (achados[j] == IntPtr.Zero) continue;
                    PONTO q = new PONTO(); q.X = o.X + (c / linhas) * esp.X; q.Y = o.Y + (c % linhas) * esp.Y; c++;
                    pidls.Add(achados[j]); pos.Add(q);
                    Icone ic = new Icone(); ic.Nome = topo[j]; ic.X = q.X; ic.Y = q.Y; saida.Add(ic);
                }
                resto.Sort(delegate(KeyValuePair<string, IntPtr> a, KeyValuePair<string, IntPtr> b)
                           { return string.Compare(a.Key, b.Key, StringComparison.CurrentCultureIgnoreCase); });
                for (int j = 0; j < resto.Count; j++)
                {
                    PONTO q = new PONTO();
                    q.X = o.X + (colunas - 1 - j / linhas) * esp.X;
                    int lin = j % linhas; if (cantoInferior) lin = linhas - 1 - lin;
                    q.Y = o.Y + lin * esp.Y;
                    pidls.Add(resto[j].Value); pos.Add(q);
                    Icone ic = new Icone(); ic.Nome = resto[j].Key; ic.X = q.X; ic.Y = q.Y; saida.Add(ic);
                }
                // 0x80 = SVSI_POSITIONITEM
                if (!simular && pidls.Count > 0)
                    v.SelectAndPositionItems((uint)pidls.Count, pidls.ToArray(), pos.ToArray(), 0x80);
                return saida;
            }
            finally { foreach (IntPtr p in todos) Marshal.FreeCoTaskMem(p); }
        }
    }
}
'@

function Initialize-Nativo {
    # Compila uma vez por processo
    if ('ArrumaPC.Nativo' -as [type]) { return }
    if ([IntPtr]::Size -ne 8) { throw 'O ArrumaPC precisa do PowerShell de 64 bits.' }
    Add-Type -TypeDefinition $script:CodigoNativo -Language CSharp
}

