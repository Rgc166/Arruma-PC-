<#
    ArrumaPC - arrumação de PCs de laboratório escolar
    Windows PowerShell 5.1 + .NET/WPF nativos. Salvar sempre em UTF-8 COM BOM.

    Modos:  (nada) interface | /auto | /simular | /silencioso
    Internos: /sistema e /sistema-simular (tarefa agendada), /instalar, /desinstalar,
              /funcoes (só carrega as funções; usado pelo runspace de trabalho)

    Ideia central: primeiro New-Plano monta a LISTA do que seria feito (sem mexer em nada);
    depois Invoke-Plano executa a lista, conferindo cada item de novo antes de mexer.
#>
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Argumentos)

$ErrorActionPreference = 'Stop'
$script:PastaScript = $PSScriptRoot
$script:ArquivoScript = $PSCommandPath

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
            x.Tamanho = ((long)d.nFileSizeHigh << 32) | d.nFileSizeLow;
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
        public static Medida Medir(string pasta, DateTime limiteUtc, bool pararNoRecente)
        {
            Medida m = new Medida();
            Stack<string> pilha = new Stack<string>(); pilha.Push(pasta);
            while (pilha.Count > 0)
            {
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

        // Projeto Unity = Assets + ProjectSettings. Outros: pastas/arquivos que marcam projeto.
        public static bool EhUnity(List<Entrada> l)
        {
            bool a = false, p = false;
            foreach (Entrada e in l)
            {
                if (!e.EhPasta) continue;
                if (e.Nome.Equals("Assets", StringComparison.OrdinalIgnoreCase)) a = true;
                if (e.Nome.Equals("ProjectSettings", StringComparison.OrdinalIgnoreCase)) p = true;
            }
            return a && p;
        }
        public static bool EhProjeto(List<Entrada> l, Regex[] pastas, Regex[] arquivos)
        {
            if (EhUnity(l)) return true;
            foreach (Entrada e in l)
                foreach (Regex r in (e.EhPasta ? pastas : arquivos))
                    if (r.IsMatch(e.Nome)) return true;
            return false;
        }
        // A pasta e um projeto, ou contem algum projeto ate certa profundidade?
        public static bool ContemProjeto(string pasta, Regex[] pastas, Regex[] arquivos, int prof)
        {
            List<Entrada> l;
            try { l = Listar(pasta); } catch { return true; }   // na duvida, protege
            if (EhProjeto(l, pastas, arquivos)) return true;
            if (prof <= 0) return false;
            foreach (Entrada e in l)
                if (e.EhPasta && !e.EhLink && ContemProjeto(e.Caminho, pastas, arquivos, prof - 1)) return true;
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
        static bool ApagarUm(string p, string raiz)
        {
            if (!Dentro(p, raiz)) return false;
            using (SafeFileHandle h = Abrir(p, 0x00010080))   // DELETE | READ_ATTRIBUTES
            {
                if (!HandleConfere(h, p)) return false;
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
        public static bool Apagar(Entrada e, string raiz, DateTime corteUtc, Limpeza r, bool simular)
        {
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
            foreach (Entrada x in l) if (!Apagar(x, raiz, corteUtc, r, simular)) tudo = false;
            if (!tudo || e.Criacao >= corteUtc) return false;
            if (simular) return true;
            return ApagarUm(e.Caminho, raiz);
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

# =====================================================================
#  2. CONFIGURAÇÃO
# =====================================================================
function Get-Valor($Objeto, [string]$Nome, $Padrao) {
    if ($null -ne $Objeto -and $null -ne $Objeto.PSObject.Properties[$Nome]) { return $Objeto.$Nome }
    return $Padrao
}
function Get-Inteiro($Objeto, [string]$Nome, [int]$Padrao, [int]$Min, [int]$Max) {
    $v = Get-Valor $Objeto $Nome $Padrao
    $n = 0
    if (-not [int]::TryParse("$v", [ref]$n) -or $n -lt $Min -or $n -gt $Max) {
        throw "config.json: '$Nome' deve ser um número inteiro entre $Min e $Max (está '$v')."
    }
    return $n
}
function Get-Logico($Objeto, [string]$Nome, [bool]$Padrao) {
    $v = Get-Valor $Objeto $Nome $Padrao
    if ($v -isnot [bool]) { throw "config.json: '$Nome' deve ser true ou false, sem aspas (está '$v')." }
    return $v
}
function Select-Preenchidos($Lista) { return @($Lista | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) }

function Import-Config([string]$Arquivo) {
    # Config ausente ou quebrado = não roda. Melhor parar do que limpar com valores adivinhados.
    if (-not [IO.File]::Exists($Arquivo)) { throw "Não achei o config.json em '$Arquivo'." }
    try { $j = [IO.File]::ReadAllText($Arquivo, [Text.Encoding]::UTF8) | ConvertFrom-Json }
    catch { throw "O config.json está com erro de digitação (vírgula, aspas ou barra invertida simples?): $(($_.Exception.Message -split '[:{]')[0])" }
    if ($null -eq $j) { throw 'O config.json está vazio.' }

    $area = Get-Valor $j 'areaDeTrabalho' $null
    $auto = Get-Valor $j 'tarefasAuto' $null
    $sis  = Get-Valor $j 'sistema' $null
    $proj = Get-Valor $j 'projetos' $null
    $cfg = @{
        PastaInstalacao  = [string](Get-Valor $j 'pastaInstalacao' 'C:\Users\Public\ArrumaPC')
        TeclaDeAtalho    = [string](Get-Valor $j 'teclaDeAtalho' 'Ctrl+Alt+L')
        Dias             = Get-Inteiro $j 'diasInatividade' 90 1 3650
        UsarLixeira      = Get-Logico  $j 'usarLixeira' $true
        DiasLogs         = Get-Inteiro $j 'diasRetencaoLogs' 30 1 3650
        SegundosResumo   = Get-Inteiro $j 'segundosResumoAuto' 10 1 600
        PastasLimpar     = Select-Preenchidos (Get-Valor $j 'pastasLimpar' @())
        Exclusoes        = Select-Preenchidos (Get-Valor $j 'exclusoes' @())
        MostrarLixeira   = Get-Logico $area 'mostrarLixeira' $true
        OrganizarIcones  = Get-Logico $area 'organizarIcones' $true
        CantoInferior    = ([string](Get-Valor $area 'cantoDosProjetos' 'superior-direito') -eq 'inferior-direito')
        ExclusoesArea    = Select-Preenchidos (Get-Valor $area 'exclusoes' @())
        Atalhos          = @(Get-Valor $area 'atalhos' @())
        ProjPastas       = Select-Preenchidos (Get-Valor $proj 'pastas' @())
        ProjArquivos     = Select-Preenchidos (Get-Valor $proj 'arquivos' @())
        IdadeTempHoras   = Get-Inteiro (Get-Valor $j 'temporarios' $null) 'idadeMinimaHoras' 1 0 8760
        SisAreaPublica   = Get-Logico $sis 'areaPublica' $true
        SisWindowsTemp   = Get-Logico $sis 'windowsTemp' $true
        SisPrefetch      = Get-Logico $sis 'prefetch' $true
        DiasQuarentena   = Get-Inteiro $sis 'diasQuarentena' 30 1 3650
        TempoMaximo      = Get-Inteiro $sis 'tempoMaximoSegundos' 300 30 3600
        DiasLixeira      = Get-Inteiro (Get-Valor $j 'lixeira' $null) 'diasParaEsvaziar' 7 0 3650
        TarefasAuto      = @{}
    }
    foreach ($t in 'areaDeTrabalho', 'downloadsEDocumentos', 'temporarios', 'sistema', 'esvaziarLixeira') {
        $cfg.TarefasAuto[$t] = Get-Logico $auto $t $false
    }
    [ArrumaPC.Entrada]::UsarAcesso = Get-Logico $j 'considerarUltimoAcesso' $true
    foreach ($a in $cfg.Atalhos) {
        $n = [string](Get-Valor $a 'nome' '')
        if (-not $n -or $n.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { throw "config.json: nome de atalho inválido: '$n'." }
    }
    $apps = Get-Valor $j 'apps' $null
    $cfg.MostrarApps = Get-Logico $apps 'mostrarMenu' $true
    $cfg.RxAppsProtegidos = @(Select-Preenchidos (Get-Valor $apps 'protegidos' $script:AppsProtegidosPadrao) | ForEach-Object { [ArrumaPC.Nativo]::Padrao($_) })
    $cfg.RxProjPastas   = [Text.RegularExpressions.Regex[]]@($cfg.ProjPastas   | ForEach-Object { [ArrumaPC.Nativo]::Padrao($_) })
    $cfg.RxProjArquivos = [Text.RegularExpressions.Regex[]]@($cfg.ProjArquivos | ForEach-Object { [ArrumaPC.Nativo]::Padrao($_) })
    # Exclusões: com "\" = caminho completo; sem "\" = nome em qualquer nível
    $cfg.RxNomes     = @($cfg.Exclusoes     | Where-Object { $_ -notmatch '\\' } | ForEach-Object { [ArrumaPC.Nativo]::Padrao($_) })
    $cfg.RxNomesArea = @($cfg.ExclusoesArea | Where-Object { $_ -notmatch '\\' } | ForEach-Object { [ArrumaPC.Nativo]::Padrao($_) })
    $cfg.CaminhosExcluidos = @(@($cfg.Exclusoes) + @($cfg.ExclusoesArea) | Where-Object { $_ -match '\\' } | ForEach-Object {
            $c = [Environment]::ExpandEnvironmentVariables($_)
            foreach ($k in 'Downloads', 'Documentos', 'AreaDeTrabalho') { $c = $c.Replace("{$k}", [string]$script:Pastas[$k]) }
            $c.TrimEnd('\')
        })
    return $cfg
}

# =====================================================================
#  3. PASTAS E VALIDAÇÃO DE CAMINHOS
# =====================================================================
function Initialize-Pastas {
    # Sempre pela API do Windows: funciona com "Lab A" e com Documentos movido para outro disco
    $script:Pastas = @{
        AreaDeTrabalho = [ArrumaPC.Nativo]::PastaConhecida('B4BFCC3A-DB2C-424C-B029-7FE99A87C641')
        Downloads      = [ArrumaPC.Nativo]::PastaConhecida('374DE290-123F-4565-9164-39C4925E467B')
        Documentos     = [ArrumaPC.Nativo]::PastaConhecida('FDD39AD0-238F-46AF-ADB4-6C85480369C7')
        Imagens        = [ArrumaPC.Nativo]::PastaConhecida('33E28130-4E1E-4676-835A-98395C3BC3BB')
        Musicas        = [ArrumaPC.Nativo]::PastaConhecida('4BD8D571-6D19-48D3-BE97-422220080E43')
        Videos         = [ArrumaPC.Nativo]::PastaConhecida('18989B1D-99B5-455B-841C-AB7C74E4DDFC')
        AreaPublica    = [Environment]::GetFolderPath('CommonDesktopDirectory')
        Temp           = $env:TEMP
        Windows        = [Environment]::GetFolderPath('Windows')
        Protegida      = Join-Path $env:ProgramFiles 'ArrumaPC'
    }
    Update-Protegidas
}

function Update-Protegidas {
    # Pastas que nunca podem ser removidas
    $script:Protegidas = New-Object Collections.Generic.List[string]
    $p = $script:Pastas
    foreach ($x in @($p.AreaDeTrabalho, $p.Downloads, $p.Documentos, $p.Imagens, $p.Musicas, $p.Videos, $p.AreaPublica,
            $p.Windows, $p.Protegida, $env:USERPROFILE, $env:APPDATA, $env:LOCALAPPDATA, $env:PUBLIC, $env:ProgramData,
            $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:OneDrive, $script:PastaScript)) {
        if ($x) { $x = $x.TrimEnd('\'); if (-not $script:Protegidas.Contains($x)) { $script:Protegidas.Add($x) } }
    }
}

function Resolve-Pasta([string]$Texto) {
    # Troca apelidos e variáveis. Devolve $null se sobrar variável sem valor, curinga, rede etc.
    if ([string]::IsNullOrWhiteSpace($Texto)) { return $null }
    $t = $Texto
    foreach ($k in 'Downloads', 'Documentos', 'AreaDeTrabalho') {
        if ($t -match "\{$k\}") {
            if (-not $script:Pastas[$k]) { return $null }
            $t = $t.Replace("{$k}", $script:Pastas[$k])
        }
    }
    $t = [Environment]::ExpandEnvironmentVariables($t)
    if ($t -match '[%{}*?]' -or $t -notmatch '^[A-Za-z]:\\') { return $null }
    try { $t = [IO.Path]::GetFullPath($t) } catch { return $null }
    if ($t.Length -le 3) { return $null }
    return $t.TrimEnd('\')
}

function Test-ContemProtegida([string]$Caminho) {
    foreach ($p in $script:Protegidas) {
        if ($p -ieq $Caminho -or [ArrumaPC.Nativo]::Dentro($p, $Caminho)) { return $true }
    }
    return $false
}

function Get-RaizSegura([string]$Caminho) {
    # Devolve o caminho REAL da pasta se ela puder ser limpa; senão lança o motivo.
    if ([string]::IsNullOrWhiteSpace($Caminho)) { throw 'caminho vazio' }
    $c = $Caminho.TrimEnd('\')
    if ($c -notmatch '^[A-Za-z]:\\.') { throw "caminho não permitido: '$Caminho'" }
    $e = [ArrumaPC.Nativo]::Ver($c)
    if ($null -eq $e -or -not $e.EhPasta) { throw "a pasta não existe: '$c'" }
    if ($e.EhLink) { throw "é um atalho de pasta (junction): '$c'" }
    $r = [ArrumaPC.Nativo]::CaminhoReal($c)
    if (-not $r -or $r -notmatch '^[A-Za-z]:\\.') { throw "não consegui confirmar o caminho real de '$c'" }
    foreach ($x in @($script:Pastas.Windows, $env:SystemRoot, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA)) {
        if ($x -and ($r -ieq $x -or [ArrumaPC.Nativo]::Dentro($r, $x))) { throw "pasta do sistema: '$r'" }
    }
    # Pastas que contêm o perfil, a Pública, o Windows... (ex.: C:\Users) são amplas demais
    foreach ($x in @($env:USERPROFILE, $env:PUBLIC, $script:Pastas.Windows, $env:ProgramFiles, $env:ProgramData)) {
        if ($x -and ($r -ieq $x -or [ArrumaPC.Nativo]::Dentro($x, $r))) { throw "pasta ampla demais: '$r'" }
    }
    if ($r -ieq $script:PastaScript) { throw "é a pasta do próprio ArrumaPC: '$r'" }
    return $r
}

function Get-TempSegura {
    # Só aceita um Temp que esteja dentro do AppData\Local do próprio usuário
    $t = $script:Pastas.Temp
    if ([string]::IsNullOrWhiteSpace($t)) { throw 'variável TEMP vazia' }
    $r = [ArrumaPC.Nativo]::CaminhoReal($t.TrimEnd('\'))
    $l = [ArrumaPC.Nativo]::CaminhoReal($env:LOCALAPPDATA)
    if (-not $r -or -not $l -or -not [ArrumaPC.Nativo]::Dentro($r, $l)) { throw "TEMP fora do lugar esperado: '$t'" }
    if ($r -notmatch '\\(Temp|Tmp)(\\\d+)?$') { throw "TEMP com nome inesperado: '$r'" }
    if ([ArrumaPC.Nativo]::Ver($r).EhLink) { throw "TEMP é um atalho de pasta: '$r'" }
    return $r
}

function Test-Excluido($Entrada, $Cfg, [switch]$Area) {
    $rx = if ($Area) { $Cfg.RxNomesArea } else { $Cfg.RxNomes }
    foreach ($r in $rx) { if ($r.IsMatch($Entrada.Nome)) { return $true } }
    foreach ($c in $Cfg.CaminhosExcluidos) {
        if ($Entrada.Caminho -like $c -or $Entrada.Caminho -like "$c\*") { return $true }
    }
    return $false
}

function Test-ContemExclusao([string]$Pasta, $Cfg) {
    # Uma exclusão por caminho lá dentro também protege a pasta inteira de ser removida de uma vez
    foreach ($c in $Cfg.CaminhosExcluidos) { if ([ArrumaPC.Nativo]::Dentro($c, $Pasta)) { return $true } }
    return $false
}

# =====================================================================
#  4. LOG, PROGRESSO E CONTADORES
# =====================================================================
$script:NomesTarefas = [ordered]@{
    areaDeTrabalho       = 'Área de Trabalho'
    downloadsEDocumentos = 'Downloads e Documentos'
    temporarios          = 'Arquivos temporários'
    sistema              = 'Limpeza do sistema'
    esvaziarLixeira      = 'Esvaziar Lixeira'
}

function Format-Tamanho([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($Bytes / 1KB))
}

function New-Resumo {
    $r = [hashtable]::Synchronized(@{
            Removidos = 0; BytesLiberados = [long]0; BytesLixeira = [long]0; BytesQuarentena = [long]0
            Pulados = 0; Mantidos = 0; Erros = 0; PastasVazias = 0
            Atalhos = (New-Object Collections.ArrayList); Avisos = (New-Object Collections.ArrayList); PorTarefa = @{}
        })
    foreach ($t in $script:NomesTarefas.Keys) { $r.PorTarefa[$t] = @{ Itens = 0; Bytes = [long]0; Rodou = $false } }
    return $r
}

function New-Contexto($Fila, [bool]$Console, $Sinal) {
    $script:Ctx = @{ Fila = $Fila; Console = $Console; Escritor = $null; ArquivoLog = ''; PastaLogs = ''
                     Linhas = $null; Resumo = (New-Resumo); Sinal = $Sinal }
}
function Test-Cancelado { return [bool]($script:Ctx.Sinal -and $script:Ctx.Sinal.Cancelar) }

function Send-Interface($Mensagem) { if ($script:Ctx.Fila) { $script:Ctx.Fila.Enqueue($Mensagem) } }

function Get-TotalLimpo($R) { return [long]($R.BytesLiberados + $R.BytesLixeira + $R.BytesQuarentena) }

function Add-Limpo([string]$Tarefa, [int]$Itens, [long]$Bytes, [string]$Tipo) {
    # Soma o quanto foi limpo (total e por tarefa) e avisa a interface (contador ao vivo)
    $r = $script:Ctx.Resumo
    $r.Removidos += $Itens
    switch ($Tipo) {
        'liberado'   { $r.BytesLiberados += $Bytes }
        'lixeira'    { $r.BytesLixeira += $Bytes }
        'quarentena' { $r.BytesQuarentena += $Bytes }
    }
    $r.PorTarefa[$Tarefa].Itens += $Itens
    $r.PorTarefa[$Tarefa].Bytes += $Bytes
    Send-Interface @{ Tipo = 'contador'; Itens = $r.Removidos; Bytes = (Get-TotalLimpo $r) }
}

function Write-Registro([string]$Texto, [string]$Nivel = 'info') {
    $linha = '[{0:HH:mm:ss}] {1}' -f (Get-Date), $Texto
    if ($script:Ctx.Escritor) { try { $script:Ctx.Escritor.WriteLine($linha) } catch { } }
    if ($script:Ctx.Console) { Write-Host $linha }
    if ($null -ne $script:Ctx.Linhas -and $script:Ctx.Linhas.Count -lt 3000) { [void]$script:Ctx.Linhas.Add($Texto) }
    Send-Interface @{ Tipo = 'log'; Texto = $Texto; Nivel = $Nivel }
}
function Add-Aviso([string]$Texto) {
    [void]$script:Ctx.Resumo.Avisos.Add($Texto)
    Write-Registro "⚠ $Texto" 'aviso'
}
function Add-Erro([string]$Texto) {
    $script:Ctx.Resumo.Erros++
    Write-Registro "✖ $Texto" 'erro'
}

function Open-Log([string]$Cabecalho) {
    $nome = '{0}_{1}_{2:yyyy-MM-dd_HHmm}.log' -f $env:COMPUTERNAME, ($env:USERNAME -replace '[\\/:*?"<>|]', '-'), (Get-Date)
    # Se a pasta do programa for só leitura, usa o perfil do usuário
    foreach ($d in @((Join-Path $script:PastaScript 'logs'), (Join-Path $env:LOCALAPPDATA 'ArrumaPC\logs'))) {
        try {
            [void][IO.Directory]::CreateDirectory($d)
            $arq = Join-Path $d $nome
            $script:Ctx.Escritor = New-Object IO.StreamWriter($arq, $true, (New-Object Text.UTF8Encoding($true)))
            $script:Ctx.Escritor.AutoFlush = $true
            $script:Ctx.ArquivoLog = $arq
            $script:Ctx.PastaLogs = $d
            break
        } catch { $script:Ctx.Escritor = $null }
    }
    Write-Registro "===== ArrumaPC | $Cabecalho | PC: $env:COMPUTERNAME | Usuário: $env:USERNAME ====="
}
function Close-Log {
    if ($script:Ctx.Escritor) { try { $script:Ctx.Escritor.Dispose() } catch { }; $script:Ctx.Escritor = $null }
}
function Remove-LogsAntigos([string]$Pasta, [int]$Dias) {
    # Só arquivos com o formato de nome dos nossos logs, direto na pasta de logs
    if (-not $Pasta) { return }
    $limite = (Get-Date).AddDays(-$Dias)
    foreach ($f in [IO.Directory]::GetFiles($Pasta, '*.log')) {
        if ([IO.Path]::GetFileName($f) -match '_\d{4}-\d{2}-\d{2}_\d{4}\.log$' -and [IO.File]::GetLastWriteTime($f) -lt $limite) {
            try { [IO.File]::Delete($f) } catch { }
        }
    }
}

function Test-Admin {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# =====================================================================
#  5. PLANO (só leitura): o que seria feito
# =====================================================================
function New-ItemPlano([string]$Tarefa, [string]$Acao, [string]$Raiz, $Entrada, [long]$Bytes, [int]$Maior, [bool]$PorIdade, [string]$Motivo) {
    return [pscustomobject]@{ Tarefa = $Tarefa; Acao = $Acao; Raiz = $Raiz; Caminho = $Entrada.Caminho; EhPasta = $Entrada.EhPasta
        Bytes = $Bytes; MaiorCaminho = $Maior; PorIdade = $PorIdade; Motivo = $Motivo }
}
function Get-AcaoPadrao($Cfg) { if ($Cfg.UsarLixeira) { return 'lixeira' } else { return 'apagar' } }

function Get-EstadoProjeto($Entrada, $Cfg) {
    # 'nao' = não é projeto; 'ativo' = usado há pouco (ou não deu para conferir); 'parado' = pode ir embora
    $limite = [DateTime]::UtcNow.AddDays(-$Cfg.Dias)
    if ($Entrada.EhPasta) {
        if (-not [ArrumaPC.Nativo]::ContemProjeto($Entrada.Caminho, $Cfg.RxProjPastas, $Cfg.RxProjArquivos, 5)) { return 'nao' }
        $m = [ArrumaPC.Nativo]::Medir($Entrada.Caminho, $limite, $true)
        if ($m.Incompleto -or $m.Arquivos -eq 0 -or $m.UltimoUso -ge $limite) { return 'ativo' }
        return 'parado'
    }
    foreach ($r in $Cfg.RxProjArquivos) {
        if ($r.IsMatch($Entrada.Nome)) { if ($Entrada.UltimoUso -ge $limite) { return 'ativo' } else { return 'parado' } }
    }
    return 'nao'
}

function Get-PlanoArea([string]$Raiz, $Cfg, [string]$Tarefa, [string]$Acao, [bool]$ManterAtalhos) {
    # Serve para a área do usuário e para a pública
    $itens = New-Object Collections.ArrayList
    $nossos = @($Cfg.Atalhos | ForEach-Object { "$($_.nome).lnk" })
    foreach ($e in [ArrumaPC.Nativo]::Listar($Raiz)) {
        if (Test-Cancelado) { break }
        if (-not $e.EhPasta -and $e.Nome -ieq 'desktop.ini') { continue }      # arquivo do próprio Windows
        if ($ManterAtalhos -and -not $e.EhPasta -and ($nossos -icontains $e.Nome)) { continue }
        if ($e.EhLink) { Write-Registro "Mantido (link ou nuvem): $($e.Caminho)"; continue }
        if ($e.EhPasta -and (Test-ContemProtegida $e.Caminho)) { Write-Registro "Mantido (pasta protegida): $($e.Caminho)"; continue }
        if ((Test-Excluido $e $Cfg -Area) -or ($e.EhPasta -and (Test-ContemExclusao $e.Caminho $Cfg))) {
            Write-Registro "Mantido (exclusão do config): $($e.Caminho)"; continue
        }
        $estado = Get-EstadoProjeto $e $Cfg
        if ($estado -eq 'ativo') {
            Write-Registro "Mantido no canto da área de trabalho (projeto em uso): $($e.Caminho)"
            $script:Ctx.Resumo.Mantidos++
            continue
        }
        $b = $e.Tamanho; $maior = $e.Caminho.Length
        if ($e.EhPasta) {
            $m = [ArrumaPC.Nativo]::Medir($e.Caminho, [DateTime]::MaxValue, $false)
            $b = $m.Bytes; $maior = [math]::Max($maior, $m.MaiorCaminho)
        }
        $motivo = if ($estado -eq 'parado') { "projeto parado há mais de $($Cfg.Dias) dias" } else { 'área de trabalho' }
        [void]$itens.Add((New-ItemPlano $Tarefa $Acao $Raiz $e $b $maior ($estado -eq 'parado') $motivo))
    }
    return , $itens
}

function Get-PlanoPasta([string]$Raiz, $Cfg) {
    # Downloads/Documentos: arquivos soltos antigos + projetos inteiros parados
    $itens = New-Object Collections.ArrayList
    $limite = [DateTime]::UtcNow.AddDays(-$Cfg.Dias)
    $acao = Get-AcaoPadrao $Cfg
    $lista = [ArrumaPC.Nativo]::Listar($Raiz)
    # A própria pasta é um projeto? (ex.: alguém abriu o Unity direto em Documentos) -> não toca em nada
    if ([ArrumaPC.Nativo]::EhUnity($lista) -or @($lista | Where-Object { $_.EhPasta -and $_.Nome -ieq '.git' }).Count) {
        Add-Aviso "'$Raiz' é ela mesma um projeto; não mexi em nada dentro."
        return , $itens
    }
    $pilha = New-Object Collections.Stack
    $pilha.Push($Raiz)
    while ($pilha.Count -gt 0 -and -not (Test-Cancelado)) {
        $dir = $pilha.Pop()
        try { $l = [ArrumaPC.Nativo]::Listar($dir) } catch { $script:Ctx.Resumo.Pulados++; Write-Registro "Pulado (sem acesso): $dir"; continue }
        if ($dir -ine $Raiz -and [ArrumaPC.Nativo]::EhProjeto($l, $Cfg.RxProjPastas, $Cfg.RxProjArquivos)) {
            # Projeto = uma unidade só. Nunca apaga arquivo solto de dentro.
            $m = [ArrumaPC.Nativo]::Medir($dir, $limite, $true)
            if (-not $m.Incompleto -and $m.Arquivos -gt 0 -and $m.UltimoUso -lt $limite -and
                -not (Test-ContemProtegida $dir) -and -not (Test-ContemExclusao $dir $Cfg)) {
                $e = [ArrumaPC.Nativo]::Ver($dir)
                [void]$itens.Add((New-ItemPlano 'downloadsEDocumentos' $acao $Raiz $e $m.Bytes $m.MaiorCaminho $true "projeto parado há mais de $($Cfg.Dias) dias"))
            } else {
                $script:Ctx.Resumo.Mantidos++
                Write-Registro "Mantido (projeto em uso): $dir"
            }
            continue
        }
        foreach ($e in $l) {
            if ($e.EhLink -or $e.EhSistema) { continue }                 # links, nuvem e arquivos do Windows
            if (Test-Excluido $e $Cfg) { continue }
            if ($e.EhPasta) {
                # Outra pasta conhecida aqui dentro (ex.: Documentos dentro de Downloads) é tratada à parte
                if ($script:Protegidas -icontains $e.Caminho) { continue }
                $pilha.Push($e.Caminho); continue
            }
            if ($e.UltimoUso -lt $limite) {
                $d = [int][math]::Floor(([DateTime]::UtcNow - $e.UltimoUso).TotalDays)
                [void]$itens.Add((New-ItemPlano 'downloadsEDocumentos' $acao $Raiz $e $e.Tamanho $e.Caminho.Length $true "sem uso há $d dias"))
            }
        }
    }
    return , $itens
}

function Invoke-LimpezaPasta([string]$Tarefa, [string]$Raiz, [DateTime]$Corte, [string]$SoPadrao, [bool]$Simular) {
    # Apaga de vez o CONTEÚDO de uma pasta temporária (a pasta em si fica)
    $rx = if ($SoPadrao) { [ArrumaPC.Nativo]::Padrao($SoPadrao) } else { $null }
    $tot = New-Object ArrumaPC.Limpeza
    foreach ($e in [ArrumaPC.Nativo]::Listar($Raiz)) {
        if (Test-Cancelado) { break }
        if ($rx -and ($e.EhPasta -or -not $rx.IsMatch($e.Nome))) { continue }
        if ($e.EhPasta -and (Test-ContemProtegida $e.Caminho)) { continue }
        $r = New-Object ArrumaPC.Limpeza
        [void][ArrumaPC.Nativo]::Apagar($e, $Raiz, $Corte, $r, $Simular)
        $tot.Removidos += $r.Removidos; $tot.Bytes += $r.Bytes; $tot.Pulados += $r.Pulados; $tot.Recentes += $r.Recentes
        if ($r.Removidos -gt 0) {
            $verbo = if ($Simular) { 'Apagaria' } else { 'Apagado' }
            Write-Registro "$verbo (temporário): $($e.Caminho)  [$($r.Removidos) arq., $(Format-Tamanho $r.Bytes)]"
            if (-not $Simular) { Add-Limpo $Tarefa $r.Removidos $r.Bytes 'liberado' }
        }
    }
    if ($tot.Pulados) { Write-Registro "Em uso ou sem acesso em ${Raiz}: $($tot.Pulados) pulados" }
    if ($tot.Recentes) { Write-Registro "Recentes demais em ${Raiz}: $($tot.Recentes) mantidos" }
    return $tot
}

function Get-Lixeira([int]$Dias) {
    # Itens da Lixeira DESTE usuário apagados há mais de N dias. Lê os arquivos $I (metadados).
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $limite = [DateTime]::UtcNow.AddDays(-$Dias)
    $achados = New-Object Collections.ArrayList
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
        if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
        $base = "$($d.Name)`$Recycle.Bin\$sid"
        $v = [ArrumaPC.Nativo]::Ver($base)
        if ($null -eq $v -or -not $v.EhPasta -or $v.EhLink) { continue }
        $base = [ArrumaPC.Nativo]::CaminhoReal($base)      # ex.: "$RECYCLE.BIN" em maiúsculas
        if (-not $base) { continue }
        try { $l = [ArrumaPC.Nativo]::Listar($base) } catch { continue }
        $porNome = @{}
        foreach ($e in $l) { $porNome[$e.Nome] = $e }
        foreach ($e in $l) {
            if ($e.EhPasta -or $e.EhLink -or $e.Nome -notmatch '^\$I[A-Z0-9]{6}') { continue }
            try { $by = [IO.File]::ReadAllBytes($e.Caminho) } catch { continue }
            if ($by.Length -lt 24) { continue }
            try { $quando = [DateTime]::FromFileTimeUtc([BitConverter]::ToInt64($by, 16)) } catch { continue }
            if ($Dias -gt 0 -and $quando -ge $limite) { continue }
            $bytes = [BitConverter]::ToInt64($by, 8)
            [void]$achados.Add(@{ Base = $base; I = $e; R = $porNome['$R' + $e.Nome.Substring(2)]; Bytes = [math]::Max([long]0, $bytes) })
        }
    }
    return , $achados
}

function Get-PlanoAtalhos($Cfg) {
    $l = New-Object Collections.ArrayList
    foreach ($a in $Cfg.Atalhos) {
        $alvo = $null
        foreach ($c in @($a.caminhos)) {
            $x = [Environment]::ExpandEnvironmentVariables([string]$c)
            if ($x -notmatch '%' -and [IO.File]::Exists($x)) { $alvo = $x; break }
        }
        [void]$l.Add(@{ Nome = [string]$a.nome; Alvo = $alvo })
    }
    return , $l
}

function New-Plano($Cfg, $Tarefas) {
    Write-Registro 'Verificando o que precisa ser arrumado…'
    $plano = @{ Itens = (New-Object Collections.ArrayList); Atalhos = @(); TempArquivos = 0; TempBytes = [long]0
                SisItens = 0; SisBytes = [long]0; LixeiraItens = 0; LixeiraBytes = [long]0 }
    foreach ($t in $script:NomesTarefas.Keys) {
        if (-not $Tarefas[$t] -or (Test-Cancelado)) { continue }
        Send-Interface @{ Tipo = 'etapa'; Texto = "Verificando: $($script:NomesTarefas[$t])…" }
        try {
            switch ($t) {
                'areaDeTrabalho' {
                    $r = Get-RaizSegura $script:Pastas.AreaDeTrabalho
                    foreach ($i in (Get-PlanoArea $r $Cfg $t (Get-AcaoPadrao $Cfg) $true)) { [void]$plano.Itens.Add($i) }
                    $plano.Atalhos = Get-PlanoAtalhos $Cfg
                }
                'downloadsEDocumentos' {
                    $feitas = @{}
                    foreach ($p in $Cfg.PastasLimpar) {
                        $x = Resolve-Pasta $p
                        if (-not $x) { Add-Aviso "Pasta ignorada no config: '$p'"; continue }
                        try { $r = Get-RaizSegura $x } catch { Add-Aviso "Pasta '$p' não será limpa: $($_.Exception.Message)"; continue }
                        if ($feitas.ContainsKey($r.ToLowerInvariant())) { continue }
                        $feitas[$r.ToLowerInvariant()] = 1
                        foreach ($i in (Get-PlanoPasta $r $Cfg)) { [void]$plano.Itens.Add($i) }
                    }
                }
                'temporarios' {
                    $x = Invoke-LimpezaPasta $t (Get-TempSegura) ([DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras)) '' $true
                    $plano.TempArquivos = $x.Removidos; $plano.TempBytes = $x.Bytes
                }
                'sistema' {
                    $s = Invoke-ParteSistema $Cfg $true
                    if ($s) { $plano.SisItens = [int]$s.itens; $plano.SisBytes = [long]$s.bytes }
                }
                'esvaziarLixeira' {
                    foreach ($x in (Get-Lixeira $Cfg.DiasLixeira)) { $plano.LixeiraItens++; $plano.LixeiraBytes += $x.Bytes }
                }
            }
        } catch { Add-Erro "$($script:NomesTarefas[$t]): $($_.Exception.Message)" }
    }
    $b = [long]0; foreach ($i in $plano.Itens) { $b += $i.Bytes }
    $plano.BytesItens = $b
    $plano.BytesTotal = [long]($b + $plano.TempBytes + $plano.SisBytes + $plano.LixeiraBytes)
    $plano.Mantidos = $script:Ctx.Resumo.Mantidos
    $plano.Pulados = $script:Ctx.Resumo.Pulados
    return $plano
}

function Show-Plano($Plano, $Cfg) {
    # Escreve o plano no log (simulação)
    foreach ($i in $Plano.Itens) {
        $v = if ($i.Acao -eq 'lixeira') { 'Iria para a Lixeira' } else { 'Seria apagado de vez' }
        Write-Registro "${v}: $($i.Caminho)  [$($i.Motivo), $(Format-Tamanho $i.Bytes)]"
        $c = Get-MotivoNaoCabe $i
        if ($c) { Write-Registro "   ↳ mas seria PULADO: $c" 'aviso' }
    }
    foreach ($a in $Plano.Atalhos) {
        if ($a.Alvo) { Write-Registro "Atalho: $($a.Nome) → $($a.Alvo)" } else { Write-Registro "Atalho pulado (programa não encontrado): $($a.Nome)" 'aviso' }
    }
    Write-Registro 'RESUMO DA SIMULAÇÃO (nada foi alterado):'
    Write-Registro "  Limparia ao todo: $(Format-Tamanho $Plano.BytesTotal)"
    Write-Registro "  Área de trabalho, Downloads e Documentos: $($Plano.Itens.Count) itens ($(Format-Tamanho $Plano.BytesItens))"
    Write-Registro "  Temporários: $($Plano.TempArquivos) arquivos ($(Format-Tamanho $Plano.TempBytes))"
    Write-Registro "  Sistema: $($Plano.SisItens) itens ($(Format-Tamanho $Plano.SisBytes))"
    Write-Registro "  Lixeira com mais de $($Cfg.DiasLixeira) dias: $($Plano.LixeiraItens) itens ($(Format-Tamanho $Plano.LixeiraBytes))"
    Write-Registro "  Projetos em uso mantidos: $($Plano.Mantidos)"
}

# =====================================================================
#  6. EXECUÇÃO
# =====================================================================
function Get-MotivoNaoCabe($Item) {
    # Devolve o motivo se o Windows fosse APAGAR DE VEZ em vez de reciclar; '' se cabe na Lixeira.
    if ($Item.Acao -ne 'lixeira') { return '' }
    if ($Item.MaiorCaminho -gt 258) { return 'nome de arquivo longo demais para a Lixeira' }
    $raiz = [IO.Path]::GetPathRoot($Item.Caminho)
    $d = New-Object IO.DriveInfo($raiz)
    if ($d.DriveType -ne 'Fixed') { return 'este disco não tem Lixeira' }
    foreach ($h in 'HKCU:', 'HKLM:') {
        $p = Get-ItemProperty -LiteralPath "$h\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" -ErrorAction SilentlyContinue
        if ((Get-Valor $p 'NoRecycleFiles' 0) -eq 1) { return 'a Lixeira está desligada por política' }
    }
    $cap = [long]0
    if ([ArrumaPC.Nativo]::GuidDoVolume($raiz) -match '(\{[0-9a-fA-F-]+\})') {
        $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\BitBucket\Volume\$($Matches[1])"
        $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if ((Get-Valor $p 'NukeOnDelete' 0) -eq 1) { return 'a Lixeira está desligada neste disco' }
        $cap = [long](Get-Valor $p 'MaxCapacity' 0) * 1MB
    }
    # Sem registro ainda: usa uma estimativa conservadora (3% do disco)
    if ($cap -le 0) { $cap = [long]($d.TotalSize * 0.03) }
    if ($Item.Bytes -gt $cap) { return "não cabe na Lixeira: $(Format-Tamanho $Item.Bytes)" }
    return ''
}

function Invoke-Remocao($Item, $Cfg) {
    # Última conferência antes de mexer: raiz ainda válida, sem links no caminho, ainda antigo
    if ((Get-RaizSegura $Item.Raiz) -ine $Item.Raiz) { throw 'a pasta mudou de lugar' }
    if (-not [ArrumaPC.Nativo]::Confere($Item.Caminho, $Item.Raiz)) { throw 'sumiu ou não passou na conferência de segurança' }
    if ($Item.EhPasta -and (Test-ContemProtegida $Item.Caminho)) { throw 'pasta protegida' }
    if ($Item.PorIdade) {
        $lim = [DateTime]::UtcNow.AddDays(-$Cfg.Dias)
        if ($Item.EhPasta) {
            $m = [ArrumaPC.Nativo]::Medir($Item.Caminho, $lim, $true)
            if ($m.Incompleto -or $m.UltimoUso -ge $lim) { throw 'foi usado agora há pouco' }
        } elseif ([ArrumaPC.Nativo]::Ver($Item.Caminho).UltimoUso -ge $lim) { throw 'foi usado agora há pouco' }
    }
    if ($Item.Acao -eq 'lixeira') {
        $nc = Get-MotivoNaoCabe $Item
        if ($nc) { $script:Ctx.Resumo.Pulados++; Write-Registro "Pulado ($nc): $($Item.Caminho)" 'aviso'; return $false }
        if ([ArrumaPC.Nativo]::Reciclar($Item.Caminho)) {
            Write-Registro "Lixeira: $($Item.Caminho)  [$($Item.Motivo), $(Format-Tamanho $Item.Bytes)]"
            Add-Limpo $Item.Tarefa 1 $Item.Bytes 'lixeira'
            return $true
        }
    } else {
        $r = New-Object ArrumaPC.Limpeza
        $ok = [ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($Item.Caminho), $Item.Raiz, [DateTime]::MaxValue, $r, $false)
        if ($r.Removidos -gt 0 -or $ok) {
            Write-Registro "Apagado de vez: $($Item.Caminho)  [$(Format-Tamanho $r.Bytes)]"
            Add-Limpo $Item.Tarefa 1 $r.Bytes 'liberado'
        }
        if ($ok) { return $true }
    }
    $script:Ctx.Resumo.Pulados++
    Write-Registro "Pulado (em uso ou sem permissão): $($Item.Caminho)"
    return $false
}

function Remove-PastasVazias($Pais, $Cfg) {
    # Só pastas que ESTA execução esvaziou; sobe até a raiz (que nunca é removida)
    foreach ($p in $Pais.GetEnumerator()) {
        $dir = $p.Key; $raiz = $p.Value
        while ([ArrumaPC.Nativo]::Dentro($dir, $raiz) -and -not (Test-ContemProtegida $dir)) {
            $e = [ArrumaPC.Nativo]::Ver($dir)
            if ($null -ne $e) {
                if ($e.EhLink -or (Test-Excluido $e $Cfg)) { break }
                if (-not [ArrumaPC.Nativo]::ApagarPastaVazia($dir, $raiz)) { break }
                $script:Ctx.Resumo.PastasVazias++
                Write-Registro "Pasta vazia removida: $dir"
            }
            $dir = [IO.Path]::GetDirectoryName($dir)
        }
    }
}

function Clear-LixeiraAntiga($Cfg) {
    $n = 0
    foreach ($x in (Get-Lixeira $Cfg.DiasLixeira)) {
        if (Test-Cancelado) { break }
        $r = New-Object ArrumaPC.Limpeza
        $ok = $true
        if ($x.R) { $ok = [ArrumaPC.Nativo]::Apagar($x.R, $x.Base, [DateTime]::MaxValue, $r, $false) }
        if ($ok) {
            [void][ArrumaPC.Nativo]::Apagar($x.I, $x.Base, [DateTime]::MaxValue, (New-Object ArrumaPC.Limpeza), $false)
            $n++
            Add-Limpo 'esvaziarLixeira' 1 $r.Bytes 'liberado'
        } else {
            $script:Ctx.Resumo.Pulados++
            if ($r.Bytes) { Add-Limpo 'esvaziarLixeira' 0 $r.Bytes 'liberado' }
        }
    }
    Write-Registro "Lixeira: $n itens com mais de $($Cfg.DiasLixeira) dias apagados de vez"
    if ($n) { [ArrumaPC.Nativo]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero) }
}

function Set-Atalhos($Plano) {
    $area = Get-RaizSegura $script:Pastas.AreaDeTrabalho
    $ws = New-Object -ComObject WScript.Shell
    foreach ($a in $Plano.Atalhos) {
        if (-not $a.Alvo) { Write-Registro "Atalho pulado (programa não encontrado): $($a.Nome)" 'aviso'; continue }
        try {
            $arq = Join-Path $area "$($a.Nome).lnk"
            $s = $ws.CreateShortcut($arq)
            if ($s.TargetPath -ine $a.Alvo -or -not [IO.File]::Exists($arq)) {
                $s.TargetPath = $a.Alvo
                $s.WorkingDirectory = [IO.Path]::GetDirectoryName($a.Alvo)
                $s.IconLocation = "$($a.Alvo),0"
                $s.Arguments = ''
                $s.Save()
                [void]$script:Ctx.Resumo.Atalhos.Add($a.Nome)
                Write-Registro "Atalho criado: $($a.Nome) → $($a.Alvo)"
            } else {
                [void]$script:Ctx.Resumo.Atalhos.Add("$($a.Nome) (já existia)")
                Write-Registro "Atalho já estava certo: $($a.Nome)"
            }
        } catch { Add-Erro "Atalho $($a.Nome): $($_.Exception.Message)" }
    }
}

function Set-IconesArea($Plano, $Cfg) {
    $lix = '{645FF040-5081-101B-9F08-00AA002F954E}'
    if ($Cfg.MostrarLixeira) {
        try {
            $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'
            if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k -Force) }
            [void](New-ItemProperty -LiteralPath $k -Name $lix -Value 0 -PropertyType DWord -Force)
            Write-Registro 'Ícone da Lixeira: visível'
        } catch { Add-Erro "Ícone da Lixeira: $($_.Exception.Message)" }
    }
    # Avisa o Explorer que a área mudou (sem reiniciar nada)
    [ArrumaPC.Nativo]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    if (-not $Cfg.OrganizarIcones) { return }
    $topo = @("::$lix") + @($Plano.Atalhos | Where-Object { $_.Alvo } | ForEach-Object { Join-Path $script:Pastas.AreaDeTrabalho "$($_.Nome).lnk" })
    for ($t = 1; $t -le 4; $t++) {
        try {
            if ($t -eq 1) { [ArrumaPC.AreaTrabalho]::Atualizar() }
            Start-Sleep -Milliseconds 900      # tempo para o Explorer mostrar os ícones novos
            $nomes = @([ArrumaPC.AreaTrabalho]::Listar() | ForEach-Object { $_.Nome })
            $faltam = @($topo | Where-Object { $nomes -inotcontains $_ })
            if ($faltam.Count -eq 0 -or $t -eq 4) {
                $n = [ArrumaPC.AreaTrabalho]::Organizar([string[]]$topo, $Cfg.CantoInferior, $false).Count
                Write-Registro "Ícones organizados: $n (atalhos à esquerda, projetos no canto direito)"
                return
            }
        } catch {
            if ($t -lt 4) { continue }
            # Reserva: sem Explorer respondendo, deixa no registro para o próximo logon
            try {
                $k = 'HKCU:\Software\Microsoft\Windows\Shell\Bags\1\Desktop'
                if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k -Force) }
                $f = [int](Get-Valor (Get-ItemProperty -LiteralPath $k) 'FFlags' 0x40200224)
                [void](New-ItemProperty -LiteralPath $k -Name FFlags -Value (($f -band (-bnot 1)) -bor 4) -PropertyType DWord -Force)
            } catch { }
            Add-Aviso "Não consegui organizar os ícones agora: $($_.Exception.Message)"
        }
    }
}

function Invoke-Plano($Plano, $Cfg, $Tarefas) {
    $total = $Plano.Itens.Count + 4
    $feito = 0
    $res = $script:Ctx.Resumo
    $res.Mantidos = $Plano.Mantidos
    $res.Pulados = $Plano.Pulados
    foreach ($t in $script:NomesTarefas.Keys) { $res.PorTarefa[$t].Rodou = [bool]$Tarefas[$t] }

    # A Lixeira antiga primeiro: assim o que for para a Lixeira AGORA continua recuperável
    if ($Tarefas.esvaziarLixeira -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Esvaziando a Lixeira antiga…' }
        try { Clear-LixeiraAntiga $Cfg } catch { Add-Erro "Lixeira: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    if ($Tarefas.sistema -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Limpando a parte do sistema…' }
        try { [void](Invoke-ParteSistema $Cfg $false) } catch { Add-Erro "Sistema: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    $pais = @{}
    foreach ($i in $Plano.Itens) {
        if (Test-Cancelado) { Add-Aviso 'Cancelado antes de terminar.'; break }
        Send-Interface @{ Tipo = 'etapa'; Texto = [IO.Path]::GetFileName($i.Caminho) }
        try {
            if ((Invoke-Remocao $i $Cfg) -and $i.Tarefa -eq 'downloadsEDocumentos') { $pais[[IO.Path]::GetDirectoryName($i.Caminho)] = $i.Raiz }
        } catch { $res.Pulados++; Write-Registro "Pulado ($($_.Exception.Message)): $($i.Caminho)" }
        $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }
    }
    try { Remove-PastasVazias $pais $Cfg } catch { Add-Erro "Pastas vazias: $($_.Exception.Message)" }

    if ($Tarefas.temporarios -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Limpando arquivos temporários…' }
        try {
            $x = Invoke-LimpezaPasta 'temporarios' (Get-TempSegura) ([DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras)) '' $false
            $res.Pulados += $x.Pulados
        } catch { Add-Erro "Temporários: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    if ($Tarefas.areaDeTrabalho -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Atalhos e ícones…' }
        try { Set-Atalhos $Plano; Set-IconesArea $Plano $Cfg } catch { Add-Erro "Área de trabalho: $($_.Exception.Message)" }
    }
    Send-Interface @{ Tipo = 'progresso'; Valor = $total; Maximo = $total }
    try { Remove-LogsAntigos $script:Ctx.PastaLogs $Cfg.DiasLogs } catch { }
    foreach ($l in (Get-TextoResumo $res)) { Write-Registro $l }
}

function Get-TextoResumo($R) {
    $l = New-Object Collections.ArrayList
    [void]$l.Add("RESUMO: $(Format-Tamanho (Get-TotalLimpo $R)) limpos (itens: $($R.Removidos))")
    [void]$l.Add("  Liberado no disco agora: $(Format-Tamanho $R.BytesLiberados)")
    [void]$l.Add("  Foi para a Lixeira (libera quando ela for esvaziada): $(Format-Tamanho $R.BytesLixeira)")
    if ($R.BytesQuarentena) { [void]$l.Add("  Foi para a quarentena: $(Format-Tamanho $R.BytesQuarentena)") }
    foreach ($t in $script:NomesTarefas.Keys) {
        $p = $R.PorTarefa[$t]
        if ($p.Rodou) { [void]$l.Add("  • $($script:NomesTarefas[$t]): $(Format-Tamanho $p.Bytes) ($($p.Itens) itens)") }
    }
    [void]$l.Add("  Pulados: $($R.Pulados) | Projetos mantidos: $($R.Mantidos) | Pastas vazias: $($R.PastasVazias) | Erros: $($R.Erros)")
    [void]$l.Add('  Atalhos: ' + $(if ($R.Atalhos.Count) { $R.Atalhos -join ', ' } else { 'nenhum' }))
    return , $l
}

# =====================================================================
#  7. PARTE DO SISTEMA (área pública, Windows\Temp, Prefetch)
# =====================================================================
# Roda como SYSTEM pela tarefa agendada, ou direto se já for admin. Não recebe NENHUM
# parâmetro de quem dispara: os alvos são fixos e as opções vêm do config protegido.
$script:TarefaReal = 'ArrumaPC-Sistema'
$script:TarefaSimular = 'ArrumaPC-Sistema-Simular'

function Invoke-Sistema($Cfg, [bool]$Simular) {
    # Usa um contexto próprio; devolve um resumo simples (que vira o status.json)
    $anterior = $script:Ctx
    $inicio = [DateTime]::UtcNow
    New-Contexto $null $false $null
    $script:Ctx.Linhas = New-Object Collections.ArrayList
    $tot = @{ itens = 0; liberados = [long]0; quarentena = [long]0; pulados = 0; mantidos = 0; erros = 0 }
    try {
        # --- Windows\Temp e Prefetch: apagados de vez ---
        $win = [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Windows)
        $alvos = @()
        if ($Cfg.SisWindowsTemp) { $alvos += , @("$win\Temp", '', [DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras)) }
        if ($Cfg.SisPrefetch)    { $alvos += , @("$win\Prefetch", '*.pf', [DateTime]::MaxValue) }
        foreach ($a in $alvos) {
            try {
                $v = [ArrumaPC.Nativo]::Ver($a[0])
                $real = [ArrumaPC.Nativo]::CaminhoReal($a[0])
                if ($null -eq $v -or $v.EhLink -or $real -ine $a[0]) { throw 'pasta não confere' }
                $x = Invoke-LimpezaPasta 'sistema' $real $a[2] $a[1] $Simular
                $tot.itens += $x.Removidos; $tot.liberados += $x.Bytes; $tot.pulados += $x.Pulados
            } catch { $tot.erros++; Write-Registro "✖ $($a[0]): $($_.Exception.Message)" 'erro' }
        }
        # --- Área de trabalho pública: vai para a quarentena ---
        if ($Cfg.SisAreaPublica) {
            try {
                $pub = $script:Pastas.AreaPublica
                $v = [ArrumaPC.Nativo]::Ver($pub)
                $real = [ArrumaPC.Nativo]::CaminhoReal($pub)
                if ($null -eq $v -or $v.EhLink -or $real -ine $pub) { throw 'a área pública não confere' }
                $itens = Get-PlanoArea $real $Cfg 'sistema' 'quarentena' $false
                $tot.mantidos = $script:Ctx.Resumo.Mantidos
                $q = Join-Path $script:Pastas.Protegida ('quarentena\{0:yyyy-MM-dd_HHmmss}' -f (Get-Date))
                foreach ($i in $itens) {
                    if ($Simular) {
                        Write-Registro "Iria para a quarentena: $($i.Caminho)  [$(Format-Tamanho $i.Bytes)]"
                        $tot.itens++; $tot.quarentena += $i.Bytes; continue
                    }
                    $ok = $false
                    if (-not $Cfg.UsarLixeira) {
                        $r = New-Object ArrumaPC.Limpeza
                        $ok = [ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($i.Caminho), $real, [DateTime]::MaxValue, $r, $false)
                        $tot.liberados += $r.Bytes
                    } else {
                        [void][IO.Directory]::CreateDirectory($q)
                        $ok = [ArrumaPC.Nativo]::MoverVerificado($i.Caminho, $real, (Join-Path $q ([IO.Path]::GetFileName($i.Caminho))))
                        if ($ok) { $tot.quarentena += $i.Bytes }
                    }
                    if ($ok) { $tot.itens++; Write-Registro "Removido da área pública: $($i.Caminho)" }
                    else { $tot.pulados++; Write-Registro "Pulado (em uso): $($i.Caminho)" }
                }
            } catch { $tot.erros++; Write-Registro "✖ Área pública: $($_.Exception.Message)" 'erro' }
        }
        # --- Quarentena e logs antigos ---
        if (-not $Simular) {
            $base = Join-Path $script:Pastas.Protegida 'quarentena'
            if ([IO.Directory]::Exists($base)) {
                foreach ($e in [ArrumaPC.Nativo]::Listar($base)) {
                    if ($e.EhPasta -and -not $e.EhLink -and $e.Criacao -lt [DateTime]::UtcNow.AddDays(-$Cfg.DiasQuarentena)) {
                        $r = New-Object ArrumaPC.Limpeza
                        [void][ArrumaPC.Nativo]::Apagar($e, $base, [DateTime]::MaxValue, $r, $false)
                        $tot.liberados += $r.Bytes
                        Write-Registro "Quarentena vencida apagada: $($e.Nome)"
                    }
                }
            }
        }
        $linhas = @($script:Ctx.Linhas)
    } finally { $script:Ctx = $anterior }
    return [pscustomobject]@{ inicio = $inicio.ToString('o'); fim = [DateTime]::UtcNow.ToString('o'); simulacao = $Simular
        itens = $tot.itens; bytes = ($tot.liberados + $tot.quarentena); liberados = $tot.liberados; quarentena = $tot.quarentena
        pulados = $tot.pulados; mantidos = $tot.mantidos; erros = $tot.erros; linhas = $linhas }
}

function Get-TarefaAgendada([string]$Nome) {
    # $null se não existir ou se este usuário não puder vê-la
    try {
        $s = New-Object -ComObject Schedule.Service
        $s.Connect()
        return $s.GetFolder('\').GetTask($Nome)
    } catch { return $null }
}

function Invoke-ParteSistema($Cfg, [bool]$Simular) {
    # Decide como rodar: direto (admin), pela tarefa agendada, ou pula avisando. Nunca pede UAC.
    if (Test-Admin) { $s = Invoke-Sistema $Cfg $Simular }
    else {
        $tarefa = Get-TarefaAgendada $(if ($Simular) { $script:TarefaSimular } else { $script:TarefaReal })
        if ($null -eq $tarefa) {
            Add-Aviso 'A tarefa do sistema não está instalada neste PC (rode o Instalar.bat). Pulei essa parte.'
            return $null
        }
        $arq = Join-Path $script:Pastas.Protegida $(if ($Simular) { 'estado\status-simulacao.json' } else { 'estado\status.json' })
        $inicio = [DateTime]::UtcNow
        [void]$tarefa.Run($null)
        $s = $null; $parada = 0
        while (([DateTime]::UtcNow - $inicio).TotalSeconds -lt $Cfg.TempoMaximo) {
            Start-Sleep -Milliseconds 500
            if (Test-Cancelado) { return $null }
            try {
                if ([IO.File]::Exists($arq) -and [IO.File]::GetLastWriteTimeUtc($arq) -ge $inicio.AddSeconds(-1)) {
                    $x = [IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json
                    $fim = [DateTime]::Parse([string]$x.fim, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
                    if ($fim.ToUniversalTime() -ge $inicio) { $s = $x; break }
                }
            } catch { }
            # 4 = rodando, 2 = na fila. Parada há 20 s sem resultado = falhou
            $estado = 0; try { $estado = $tarefa.State } catch { }
            if ($estado -eq 4 -or $estado -eq 2) { $parada = 0 } else { $parada++ }
            if ($parada -gt 40) { break }
        }
        if ($null -eq $s) { Add-Aviso 'A tarefa do sistema não respondeu a tempo. Segui sem ela.'; return $null }
        if ($s.PSObject.Properties['falha']) { Add-Aviso "A tarefa do sistema falhou: $($s.falha)"; return $null }
    }
    foreach ($l in @($s.linhas)) { if ($l) { Write-Registro "[sistema] $l" } }
    if (-not $Simular) {
        if ($s.itens -or $s.liberados) { Add-Limpo 'sistema' ([int]$s.itens) ([long]$s.liberados) 'liberado' }
        if ($s.quarentena) { Add-Limpo 'sistema' 0 ([long]$s.quarentena) 'quarentena' }
        $script:Ctx.Resumo.Pulados += [int]$s.pulados
        $script:Ctx.Resumo.Erros += [int]$s.erros
    }
    return $s
}

function Invoke-ModoSistema([bool]$Simular) {
    # Ponto de entrada da tarefa agendada (SYSTEM)
    if (-not (Test-Admin)) { exit 5 }
    $estado = Join-Path (Join-Path $env:ProgramFiles 'ArrumaPC') 'estado'
    [void][IO.Directory]::CreateDirectory($estado)
    # O compilador do .NET usa TEMP: aponta para uma pasta onde aluno não escreve
    $tmp = Join-Path $estado 'tmp'
    [void][IO.Directory]::CreateDirectory($tmp)
    $env:TEMP = $tmp; $env:TMP = $tmp
    try {
        Initialize-Nativo
        Initialize-Pastas
        $s = Invoke-Sistema (Import-Config (Join-Path $script:PastaScript 'config.json')) $Simular
    } catch {
        $s = [pscustomobject]@{ fim = [DateTime]::UtcNow.ToString('o'); falha = $_.Exception.Message; linhas = @() }
    }
    $arq = Join-Path $estado $(if ($Simular) { 'status-simulacao.json' } else { 'status.json' })
    $utf8 = New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText("$arq.novo", ($s | ConvertTo-Json -Depth 4), $utf8)
    if ([IO.File]::Exists($arq)) { [IO.File]::Delete($arq) }
    [IO.File]::Move("$arq.novo", $arq)
}

# =====================================================================
#  7B. APPS: listar e desinstalar
# =====================================================================
# Regras de segurança:
#  - Nunca usa a tarefa do SYSTEM: app do PC inteiro sempre pede administrador (UAC), uma vez por lote.
#  - O processo administrador só recebe IDENTIFICADORES; ele mesmo relê o comando no HKLM
#    (que aluno não altera) e mostra a lista para confirmar de novo.
#  - Comando vindo do HKCU (que o aluno altera) nunca roda como administrador por esse caminho.
$script:AppsProtegidosPadrao = @('Veyon*', 'LanSchool*', 'Microsoft Edge*', '*WebView*', 'Microsoft Visual C++*', 'Microsoft .NET*',
    'Microsoft Windows Desktop Runtime*', 'Microsoft ASP.NET*', 'Microsoft Update Health*', 'Update for*Windows*',
    'Verificação de integridade*', 'AMD *', 'NVIDIA*', 'Intel*', 'Realtek*', '*Driver*',
    'Microsoft Store', 'Instalador de Aplicativo', 'App Installer', 'Segurança do Windows', 'Configurações')
$script:ChaveUninstall = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'

function Open-ChaveApps([string]$Origem) {
    # HKLM64 | HKLM32 | HKCU  ->  chave "Uninstall" (só leitura)
    $h = if ($Origem -eq 'HKCU') { 'CurrentUser' } else { 'LocalMachine' }
    $v = if ($Origem -eq 'HKLM32') { 'Registry32' } else { 'Registry64' }
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$h, [Microsoft.Win32.RegistryView]$v)
    return $b.OpenSubKey($script:ChaveUninstall)
}

function Get-DadosApp([string]$Origem, [string]$Chave) {
    # Lê uma entrada do registro; $null se não existir (ou seja: app já desinstalado)
    $raiz = Open-ChaveApps $Origem
    if ($null -eq $raiz) { return $null }
    try {
        $k = $raiz.OpenSubKey($Chave)
        if ($null -eq $k) { return $null }
        try {
            $d = @{ Origem = $Origem; Chave = $Chave }
            foreach ($n in 'DisplayName', 'DisplayVersion', 'Publisher', 'UninstallString', 'QuietUninstallString', 'ParentKeyName', 'InstallLocation') { $d[$n] = [string]$k.GetValue($n, '') }
            foreach ($n in 'SystemComponent', 'NoRemove', 'WindowsInstaller', 'EstimatedSize') {
                $x = [long]0; [void][long]::TryParse([string]$k.GetValue($n, 0), [ref]$x); $d[$n] = $x
            }
            return $d
        } finally { $k.Close() }
    } finally { $raiz.Close() }
}

function Split-Comando([string]$Texto) {
    # Separa programa e argumentos. Só aceita programa que exista de verdade. $null se não der.
    $t = [Environment]::ExpandEnvironmentVariables($Texto).Trim()
    if (-not $t) { return $null }
    $sis = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32'
    if ($t -match '^"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $arg = $Matches[2] }
    else {
        # Sem aspas e com espaços (ex.: C:\Program Files\App\un.exe /x): testa cada ".exe" até achar o arquivo
        $exe = $null; $arg = ''
        foreach ($m in [regex]::Matches($t, '(?i)\.(exe|com|bat|cmd)(?=\s|$)')) {
            $fim = $m.Index + $m.Length
            $c = $t.Substring(0, $fim)
            if ($c -notmatch '[\\/]' -or [IO.File]::Exists($c)) { $exe = $c; $arg = $t.Substring($fim).Trim(); break }
        }
        if (-not $exe -and $t -match '^(?i)(msiexec|rundll32)\s+(.*)$') { $exe = "$($Matches[1]).exe"; $arg = $Matches[2] }
    }
    if (-not $exe) { return $null }
    if ($exe -notmatch '[\\/]') {
        # Nome solto: só programas do próprio Windows, para não pegar um .exe qualquer do PATH
        switch -Regex ($exe) {
            '^(?i)msiexec\.exe$|^(?i)rundll32\.exe$' { $exe = Join-Path $sis $exe }
            '^(?i)powershell\.exe$' { $exe = Join-Path $sis 'WindowsPowerShell\v1.0\powershell.exe' }
            default { return $null }
        }
    }
    if ($exe -notmatch '^[A-Za-z]:\\' -or -not [IO.File]::Exists($exe)) { return $null }
    return @{ Arquivo = $exe; Args = $arg }
}

function Test-Nsis([string]$Exe) {
    # Desinstaladores NSIS têm a marca "Nullsoft" no começo do arquivo e aceitam /S (silencioso)
    try {
        $f = [IO.File]::Open($Exe, 'Open', 'Read', 'ReadWrite')
        try {
            $b = New-Object byte[] 524288
            $n = $f.Read($b, 0, $b.Length)
            return ([Text.Encoding]::ASCII.GetString($b, 0, $n).IndexOf('Nullsoft', [StringComparison]::Ordinal) -ge 0)
        } finally { $f.Close() }
    } catch { return $false }
}

function Get-ComandoApp($D) {
    # Escolhe como desinstalar: silencioso quando o instalador permite; senão abre a janela do app
    if ($D.Chave -match '^\{[0-9A-Fa-f-]{36}\}$' -and ($D.WindowsInstaller -eq 1 -or $D.UninstallString -match '(?i)^"?([^"]*\\)?msiexec')) {
        return @{ Arquivo = (Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\msiexec.exe'); Args = "/x $($D.Chave) /qn /norestart REBOOT=ReallySuppress"; Silencioso = $true; Msi = $true }
    }
    if ($D.QuietUninstallString) {
        $c = Split-Comando $D.QuietUninstallString
        if ($c) { return @{ Arquivo = $c.Arquivo; Args = $c.Args; Silencioso = $true; Msi = $false } }
    }
    $c = Split-Comando $D.UninstallString
    if (-not $c) { return $null }
    if ([IO.Path]::GetFileName($c.Arquivo) -match '^(?i)unins\d{3}\.exe$') {
        return @{ Arquivo = $c.Arquivo; Args = "$($c.Args) /VERYSILENT /SUPPRESSMSGBOXES /NORESTART".Trim(); Silencioso = $true; Msi = $false }
    }
    if ([IO.Path]::GetFileName($c.Arquivo) -match '(?i)^un' -and (Test-Nsis $c.Arquivo)) {
        return @{ Arquivo = $c.Arquivo; Args = "$($c.Args) /S".Trim(); Silencioso = $true; Msi = $false }
    }
    return @{ Arquivo = $c.Arquivo; Args = $c.Args; Silencioso = $false; Msi = $false }
}

function Test-AppProtegido([string]$Nome, $Cfg) {
    foreach ($r in $Cfg.RxAppsProtegidos) { if ($r.IsMatch($Nome)) { return $true } }
    return $false
}

function New-AppItem([string]$Id, [string]$Nome, [string]$Detalhe, [string]$Escopo, [bool]$Silencioso, [long]$Bytes, [string]$Motivo) {
    $a = New-Object ArrumaPC.App
    $a.Id = $Id; $a.Nome = $Nome; $a.Escopo = $Escopo; $a.Bytes = $Bytes; $a.Silencioso = $Silencioso
    $a.Detalhe = $Detalhe
    $a.TamanhoTexto = $(if ($Bytes -gt 0) { Format-Tamanho $Bytes } else { '' })
    $a.Inicial = $(if ($Motivo) { '🔒' } else { $Nome.Substring(0, 1).ToUpperInvariant() })
    $a.Pode = -not $Motivo
    $a.Dica = $(if ($Motivo) { $Motivo } elseif ($Silencioso) { 'Desinstala sozinho, sem perguntas.' } else { 'Abre o desinstalador do próprio app: siga a janela dele.' })
    return $a
}

function Get-AppsInstalados($Cfg, [bool]$SoMaquina) {
    $l = New-Object 'Collections.Generic.List[ArrumaPC.App]'
    $origens = if ($SoMaquina) { @('HKLM64', 'HKLM32') } else { @('HKLM64', 'HKLM32', 'HKCU') }
    foreach ($o in $origens) {
        $raiz = Open-ChaveApps $o
        if ($null -eq $raiz) { continue }
        $nomes = $raiz.GetSubKeyNames(); $raiz.Close()
        foreach ($n in $nomes) {
            try {
                $d = Get-DadosApp $o $n
                # Mesmos filtros do "Adicionar ou remover programas" do Windows
                if (-not $d -or -not $d.DisplayName.Trim() -or $d.SystemComponent -eq 1 -or $d.ParentKeyName) { continue }
                if (-not $d.UninstallString -and -not $d.QuietUninstallString -and $d.WindowsInstaller -ne 1) { continue }
                $cmd = Get-ComandoApp $d
                $motivo = ''
                if ($d.NoRemove -eq 1 -or (Test-AppProtegido $d.DisplayName $Cfg)) { $motivo = 'Protegido: não pode ser desinstalado por aqui.' }
                elseif (-not $cmd) { $motivo = 'O desinstalador deste app não foi encontrado no PC.' }
                $det = @()
                $det += $(if ($o -eq 'HKCU') { 'só deste usuário' } else { 'PC inteiro (admin)' })
                if ($cmd -and -not $cmd.Silencioso) { $det += 'abre janela' }
                if ($d.Publisher) { $det += $d.Publisher.Trim() }
                if ($d.DisplayVersion) { $det += $d.DisplayVersion }
                $esc = if ($o -eq 'HKCU') { 'usuario' } else { 'maquina' }
                $l.Add((New-AppItem "$o|$n" $d.DisplayName.Trim() ($det -join '  •  ') $esc ([bool]($cmd -and $cmd.Silencioso)) ($d.EstimatedSize * 1024) $motivo))
            } catch { }
        }
    }
    if (-not $SoMaquina) {
        # Apps da Loja deste usuário que aparecem no Menu Iniciar
        try {
            $iniciar = @{}
            foreach ($s in Get-StartApps) { if ($s.AppID -match '^([^!]+)!') { if (-not $iniciar.ContainsKey($Matches[1])) { $iniciar[$Matches[1]] = $s.Name } } }
            foreach ($p in Get-AppxPackage) {
                if ($p.IsFramework -or $p.NonRemovable -or "$($p.SignatureKind)" -eq 'System' -or -not $iniciar.ContainsKey($p.PackageFamilyName)) { continue }
                $nome = $iniciar[$p.PackageFamilyName]
                $motivo = if ((Test-AppProtegido $nome $Cfg) -or (Test-AppProtegido $p.Name $Cfg)) { 'Protegido: não pode ser desinstalado por aqui.' } else { '' }
                $l.Add((New-AppItem "APPX|$($p.PackageFullName)" $nome "só deste usuário  •  Loja da Microsoft  •  $($p.Version)" 'loja' $true 0 $motivo))
            }
        } catch { Write-Registro "Não consegui listar os apps da Loja: $($_.Exception.Message)" 'aviso' }
    }
    return , $l
}

function Test-AppPresente([string]$Id) {
    $o, $n = $Id -split '\|', 2
    if ($o -eq 'APPX') { return [bool](Get-AppxPackage | Where-Object { $_.PackageFullName -eq $n }) }
    return ($null -ne (Get-DadosApp $o $n))
}

function Wait-Desinstalador($Proc, [string]$Id, [bool]$Silencioso) {
    # Muitos desinstaladores abrem outro processo e fecham o primeiro: acompanha os "filhos" também.
    # Nunca mata processo. Termina quando o app some do registro ou quando nada mais está rodando.
    $limite = (Get-Date).AddMinutes($(if ($Silencioso) { 15 } else { 30 }))
    $familia = @{}; if ($Proc) { $familia[[int]$Proc.Id] = 1 }
    $parado = 0
    while ((Get-Date) -lt $limite) {
        Start-Sleep -Milliseconds 1000
        $vivos = 0
        try {
            $todos = @(Get-CimInstance -ClassName Win32_Process -Property ProcessId, ParentProcessId)
            foreach ($volta in 1..3) { foreach ($p in $todos) { if ($familia.ContainsKey([int]$p.ParentProcessId)) { $familia[[int]$p.ProcessId] = 1 } } }
            foreach ($p in $todos) { if ($familia.ContainsKey([int]$p.ProcessId)) { $vivos++ } }
        } catch { if ($Proc -and -not $Proc.HasExited) { $vivos = 1 } }
        $presente = Test-AppPresente $Id
        if (-not $presente -and $vivos -eq 0) { return 'removido' }
        if (-not $presente) { $parado++; if ($parado -ge 20) { return 'removido' }; continue }   # sumiu; só falta a janela final do app
        if ($vivos -eq 0) { $parado++; if ($parado -ge 12) { return 'ficou' } } else { $parado = 0 }
        if ((Test-Cancelado) -and -not $Silencioso) { return 'cancelado' }
    }
    return 'demorou'
}

function Uninstall-UmApp([string]$Id, $Cfg) {
    # Devolve @{ Nome; Ok; Bytes; Texto }
    $o, $n = $Id -split '\|', 2
    $r = @{ Id = $Id; Nome = $n; Ok = $false; Bytes = [long]0; Texto = '' }
    if ($o -eq 'APPX') {
        $p = Get-AppxPackage | Where-Object { $_.PackageFullName -eq $n }
        if (-not $p) { $r.Texto = 'já não estava instalado'; return $r }
        $s = Get-StartApps | Where-Object { $_.AppID -like "$($p.PackageFamilyName)!*" } | Select-Object -First 1
        if ($s) { $r.Nome = $s.Name }
        if ($p.IsFramework -or $p.NonRemovable -or (Test-AppProtegido $r.Nome $Cfg) -or (Test-AppProtegido $p.Name $Cfg)) { $r.Texto = 'protegido'; return $r }
        Remove-AppxPackage -Package $n -ErrorAction Stop
        $r.Ok = -not (Test-AppPresente $Id)
        $r.Texto = if ($r.Ok) { 'desinstalado' } else { 'continua instalado' }
        return $r
    }
    if ($o -notin 'HKLM64', 'HKLM32', 'HKCU' -or -not $n -or $n -match '[\\]') { $r.Texto = 'identificador inválido'; return $r }
    $d = Get-DadosApp $o $n
    if (-not $d) { $r.Texto = 'já não estava instalado'; return $r }
    $r.Nome = $d.DisplayName.Trim(); $r.Bytes = $d.EstimatedSize * 1024
    if ($d.NoRemove -eq 1 -or $d.SystemComponent -eq 1 -or (Test-AppProtegido $r.Nome $Cfg)) { $r.Texto = 'protegido'; return $r }
    $cmd = Get-ComandoApp $d
    if (-not $cmd) { $r.Texto = 'desinstalador não encontrado'; return $r }
    Write-Registro "Desinstalando $($r.Nome): $($cmd.Arquivo) $($cmd.Args)"

    for ($tentativa = 1; $tentativa -le 4; $tentativa++) {
        $pi = New-Object Diagnostics.ProcessStartInfo
        $pi.FileName = $cmd.Arquivo; $pi.Arguments = $cmd.Args
        $pi.UseShellExecute = $true
        $pi.WorkingDirectory = [Environment]::GetFolderPath('System')
        try { $proc = [Diagnostics.Process]::Start($pi) }
        catch { $r.Texto = "não abriu: $($_.Exception.InnerException.Message)"; return $r }
        $fim = Wait-Desinstalador $proc $Id $cmd.Silencioso
        $codigo = $null; try { if ($proc -and $proc.HasExited) { $codigo = $proc.ExitCode } } catch { }
        # 1618 = outra instalação MSI em andamento: espera e tenta de novo
        if ($cmd.Msi -and $codigo -eq 1618 -and $tentativa -lt 4) { Write-Registro 'Outra instalação em andamento; tentando de novo em 20 s…'; Start-Sleep 20; continue }
        break
    }
    $r.Ok = ($fim -eq 'removido')
    $r.Texto = switch ($fim) {
        'removido' { if ($codigo -in 3010, 1641) { 'desinstalado (pede para reiniciar o PC)' } else { 'desinstalado' } }
        'demorou' { 'ainda estava desinstalando quando desisti de esperar' }
        'cancelado' { 'parei de esperar; a janela do app continua aberta' }
        default { if ($cmd.Msi -and $codigo -in 1602, 1223) { 'cancelado' } elseif ($null -ne $codigo -and $codigo -ne 0) { "continua instalado (código $codigo)" } else { 'continua instalado (cancelado ou recusado pelo app)' } }
    }
    return $r
}

function Get-ScriptElevado {
    # Qual cópia pode rodar como administrador: a protegida; ou a do pendrive se não houver instalação
    $prot = Join-Path $script:Pastas.Protegida 'ArrumaPC.ps1'
    if ([IO.File]::Exists($prot)) { return $prot }
    if ($env:PUBLIC -and [ArrumaPC.Nativo]::Dentro($script:ArquivoScript, $env:PUBLIC)) { throw 'Falta a cópia protegida do ArrumaPC. Rode o Instalar.bat de novo.' }
    return $script:ArquivoScript
}

function ConvertFrom-IdsApps([string[]]$Lista) {
    # Lê os identificadores da linha de comando. Só aceita apps do PC inteiro (HKLM).
    for ($i = 0; $i -lt $Lista.Count - 1; $i++) {
        if ($Lista[$i] -ieq '/apps-admin') {
            $t = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Lista[$i + 1]))
            return [string[]]@($t -split "`n" | Where-Object { $_ -match '^HKLM(32|64)\|[^\\|]+$' })
        }
    }
    return [string[]]@()
}

function Invoke-AppsElevado($Ids) {
    # Abre UMA janela de administrador para todos os apps do PC inteiro e espera ela fechar
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((@($Ids) -join "`n")))
    if ($b64.Length -gt 7000) { throw 'Muitos apps de uma vez. Selecione menos e repita.' }
    $sc = Get-ScriptElevado
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $pi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$sc`" /apps-admin $b64"
    $pi.UseShellExecute = $true; $pi.Verb = 'runas'; $pi.WindowStyle = 'Hidden'
    try { $p = [Diagnostics.Process]::Start($pi) } catch { throw 'O pedido de administrador foi recusado. Nenhum app do PC inteiro foi desinstalado.' }
    while ($p -and -not $p.HasExited) { Start-Sleep -Milliseconds 500; if (Test-Cancelado) { return } }
}

function Invoke-TrabalhoApps([string]$Etapa, $Ids, $Fila, $Sinal, [bool]$SoMaquina) {
    # Etapa: apps-listar | apps-desinstalar
    New-Contexto $Fila $false $Sinal
    $fim = @{ Tipo = 'fim'; Etapa = $Etapa; Ok = $false; Apps = $null; Resultados = @(); Plano = $null; Resumo = $script:Ctx.Resumo; Log = ''; Erro = '' }
    try {
        Initialize-Nativo
        Initialize-Pastas
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        if ($Etapa -eq 'apps-desinstalar') {
            $script:Trava = $null
            if (-not (Enter-Exclusivo 'Local\ArrumaPC-Apps')) { throw 'Já existe uma desinstalação em andamento. Espere terminar.' }
            Open-Log 'desinstalação de apps'
            $fim.Log = $script:Ctx.ArquivoLog
            $admin = Test-Admin
            $todos = @($Ids)
            $aqui = @($todos | Where-Object { $admin -or $_ -notmatch '^HKLM' })
            if ($SoMaquina) { $aqui = @($todos | Where-Object { $_ -match '^HKLM' }) }
            $pc = @(if (-not $admin) { $todos | Where-Object { $_ -match '^HKLM' } })
            $res = New-Object Collections.ArrayList
            $n = 0
            foreach ($id in $aqui) {
                if (Test-Cancelado) { Write-Registro 'Cancelado: os próximos apps não foram desinstalados.'; break }
                $n++
                $d = $null; $o, $c = $id -split '\|', 2
                if ($o -ne 'APPX') { $d = Get-DadosApp $o $c }
                Send-Interface @{ Tipo = 'etapa'; Texto = "($n de $($todos.Count)) Desinstalando $(if ($d) { $d.DisplayName } else { $c })…" }
                try { $r = Uninstall-UmApp $id $cfg }
                catch { $r = @{ Id = $id; Nome = $c; Ok = $false; Bytes = [long]0; Texto = $_.Exception.Message } }
                [void]$res.Add($r)
                Write-Registro "$(if ($r.Ok) { '✔' } else { '✖' }) $($r.Nome): $($r.Texto)"
                Send-Interface @{ Tipo = 'progresso'; Valor = $n; Maximo = $todos.Count }
            }
            Exit-Exclusivo     # a janela de administrador usa a mesma trava
            if ($pc.Count -and -not (Test-Cancelado)) {
                $antes = @{}
                foreach ($id in $pc) { $o, $c = $id -split '\|', 2; $antes[$id] = Get-DadosApp $o $c }
                Send-Interface @{ Tipo = 'etapa'; Texto = 'Continue na janela de administrador…' }
                $erro = ''
                try { Invoke-AppsElevado $pc } catch { $erro = $_.Exception.Message; Write-Registro "✖ $erro" }
                foreach ($id in $pc) {
                    $a = $antes[$id]; if (-not $a) { continue }
                    $saiu = -not (Test-AppPresente $id)
                    $texto = if ($saiu) { 'desinstalado' } elseif ($erro) { 'pedido de administrador recusado' } else { 'continua instalado' }
                    [void]$res.Add(@{ Id = $id; Nome = $a.DisplayName; Ok = $saiu; Bytes = ($a.EstimatedSize * 1024); Texto = $texto })
                    Write-Registro "$(if ($saiu) { '✔' } else { '✖' }) $($a.DisplayName): $texto"
                }
            }
            $fim.Resultados = $res
            $b = [long]0; foreach ($r in $res) { if ($r.Ok) { $b += $r.Bytes } }
            Write-Registro "RESUMO: $(@($res | Where-Object { $_.Ok }).Count) de $($todos.Count) apps desinstalados (≈ $(Format-Tamanho $b))"
        }
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Lendo os apps do PC…' }
        $fim.Apps = Get-AppsInstalados $cfg $SoMaquina
        $fim.Ok = $true
    } catch {
        $fim.Erro = $_.Exception.Message
        Write-Registro "✖ $($_.Exception.Message)" 'erro'
    } finally { Exit-Exclusivo; Close-Log }
    $Fila.Enqueue($fim)
}

# =====================================================================
#  8. TRABALHO (roda inline no /silencioso e num runspace separado na interface)
# =====================================================================
function Enter-Exclusivo([string]$Nome = 'Local\ArrumaPC-Trabalho') {
    # Só uma execução por vez nesta sessão. Só o TRABALHO trava: deixar a janela aberta não
    # impede um /auto vindo do Veyon.
    try { $script:Trava = New-Object Threading.Mutex($false, $Nome) } catch { $script:Trava = $null; return $false }   # em uso pela janela de admin
    $ok = $false
    try { $ok = $script:Trava.WaitOne(0) }
    catch { $ok = ($_.Exception.InnerException -is [Threading.AbandonedMutexException]) }   # dono anterior morreu: é nossa
    if (-not $ok) { $script:Trava.Dispose(); $script:Trava = $null }
    return $ok
}
function Exit-Exclusivo {
    if ($script:Trava) { try { $script:Trava.ReleaseMutex() } catch { }; $script:Trava.Dispose(); $script:Trava = $null }
}

function Invoke-Trabalho([string]$Etapa, $Tarefas, $Fila, $Sinal, $Plano, [bool]$Console) {
    # Etapa: simular | planejar | executar | tudo
    New-Contexto $Fila $Console $Sinal
    $fim = @{ Tipo = 'fim'; Etapa = $Etapa; Ok = $false; Plano = $null; Resumo = $script:Ctx.Resumo; Log = ''; Erro = '' }
    try {
        Initialize-Nativo
        Initialize-Pastas
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        if (-not $Tarefas) { $Tarefas = $cfg.TarefasAuto }
        if (-not (Enter-Exclusivo)) { throw 'O ArrumaPC já está trabalhando neste PC. Espere terminar.' }
        Open-Log $(switch ($Etapa) { 'simular' { 'SIMULAÇÃO' } 'planejar' { 'verificação' } 'executar' { 'arrumação' } default { 'arrumação automática' } })
        $fim.Log = $script:Ctx.ArquivoLog
        if ($Etapa -ne 'executar') { $Plano = New-Plano $cfg $Tarefas }
        if ($Etapa -eq 'simular') { Show-Plano $Plano $cfg }
        if ($Etapa -eq 'executar' -or $Etapa -eq 'tudo') { Invoke-Plano $Plano $cfg $Tarefas }
        $fim.Plano = $Plano
        $fim.Ok = $true
    } catch {
        $fim.Erro = $_.Exception.Message
        if (-not $script:Ctx.Escritor) { Open-Log 'falha'; $fim.Log = $script:Ctx.ArquivoLog }
        Write-Registro "✖ $($_.Exception.Message)" 'erro'
    } finally {
        Exit-Exclusivo
        Close-Log
    }
    if ($Fila) { $Fila.Enqueue($fim) } else { return $fim }
}

function Start-Trabalho([string]$Etapa, $Tarefas, $Plano) {
    # Cria o runspace separado. A interface só lê a fila; nunca espera pelo trabalho.
    $fila = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'
    $sinal = [hashtable]::Synchronized(@{ Cancelar = $false })
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.ThreadOptions = 'ReuseThread'
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($Arquivo, $Etapa, $Tarefas, $Fila, $Sinal, $Plano)
            . $Arquivo /funcoes
            if ($Etapa -like 'apps-*') { Invoke-TrabalhoApps $Etapa $Tarefas $Fila $Sinal ([bool]$Plano) }
            else { Invoke-Trabalho $Etapa $Tarefas $Fila $Sinal $Plano $false }
        }).AddArgument($script:ArquivoScript).AddArgument($Etapa).AddArgument($Tarefas).AddArgument($fila).AddArgument($sinal).AddArgument($Plano)
    return @{ PS = $ps; RS = $rs; Fila = $fila; Sinal = $sinal; Async = $ps.BeginInvoke(); Fim = $null; Etapa = $Etapa }
}

function Read-Trabalho($Trab, [scriptblock]$AoReceber) {
    # Chamado pelo relógio da interface (Dispatcher). Limite por volta para nunca congelar.
    $m = $null; $n = 0
    while ($n -lt 250 -and $Trab.Fila.TryDequeue([ref]$m)) {
        $n++
        if ($m.Tipo -eq 'fim') { $Trab.Fim = $m } else { & $AoReceber $m }
    }
    if (-not $Trab.Fim -and $Trab.Async.IsCompleted -and $Trab.Fila.IsEmpty) {
        # Morreu antes de avisar (ex.: erro ao carregar o script)
        $e = if ($Trab.PS.Streams.Error.Count) { "$($Trab.PS.Streams.Error[0])" } elseif ($Trab.PS.InvocationStateInfo.Reason) { $Trab.PS.InvocationStateInfo.Reason.Message } else { 'o trabalho parou sem avisar' }
        $Trab.Fim = @{ Tipo = 'fim'; Etapa = ''; Ok = $false; Plano = $null; Resumo = (New-Resumo); Log = ''; Erro = $e }
    }
}
function Close-Trabalho($Trab) {
    try { $Trab.PS.Dispose(); $Trab.RS.Dispose() } catch { }
}

# =====================================================================
#  9. INTERFACE (WPF) - azul-escuro com branco
# =====================================================================
$script:XamlEstilos = @'
    <SolidColorBrush x:Key="Fundo" Color="#0A1530"/>
    <SolidColorBrush x:Key="Cartao" Color="#122145"/>
    <SolidColorBrush x:Key="Borda" Color="#2B3F70"/>
    <SolidColorBrush x:Key="Destaque" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="Texto" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="Suave" Color="#B4C3E2"/>
    <Style x:Key="Botao" TargetType="Button">
      <Setter Property="Foreground" Value="{StaticResource Fundo}"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="14"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="{StaticResource Destaque}"/><Setter Property="Height" Value="40"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="10" BorderThickness="1" BorderBrush="{StaticResource Destaque}" Padding="14,0">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.82"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="BotaoFraco" TargetType="Button" BasedOn="{StaticResource Botao}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="{StaticResource Destaque}"/>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/><Setter Property="Foreground" Value="{StaticResource Destaque}"/>
      <Setter Property="Background" Value="#1C2E5A"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ProgressBar">
        <Grid><Border x:Name="PART_Track" CornerRadius="4" Background="{TemplateBinding Background}"/>
          <Border x:Name="PART_Indicator" CornerRadius="4" HorizontalAlignment="Left" Background="{TemplateBinding Foreground}"/>
          <Border x:Name="Ind" CornerRadius="4" Background="{TemplateBinding Foreground}" Visibility="Collapsed" Opacity="0.4"/></Grid>
        <ControlTemplate.Triggers><Trigger Property="IsIndeterminate" Value="True">
          <Setter TargetName="Ind" Property="Visibility" Value="Visible"/><Setter TargetName="PART_Indicator" Property="Visibility" Value="Collapsed"/>
          <Trigger.EnterActions><BeginStoryboard x:Name="sb"><Storyboard RepeatBehavior="Forever" AutoReverse="True">
            <DoubleAnimation Storyboard.TargetName="Ind" Storyboard.TargetProperty="Opacity" From="0.15" To="0.8" Duration="0:0:0.8"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><StopStoryboard BeginStoryboardName="sb"/></Trigger.ExitActions>
        </Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar"><Setter Property="Width" Value="8"/><Setter Property="MinWidth" Value="8"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Track x:Name="PART_Track" IsDirectionReversed="True">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#4A64A3"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="Chave" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="{StaticResource Texto}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="c" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="12" Padding="14,8">
          <Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ContentPresenter VerticalAlignment="Center"/>
            <Border x:Name="t" Grid.Column="1" Width="40" Height="22" CornerRadius="11" Background="#2B3F70" VerticalAlignment="Center" Margin="10,0,0,0">
              <Ellipse x:Name="p" Width="16" Height="16" Fill="#B4C3E2" HorizontalAlignment="Left" Margin="3,0"/></Border>
          </Grid></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="{StaticResource Destaque}"/>
            <Setter TargetName="p" Property="HorizontalAlignment" Value="Right"/><Setter TargetName="p" Property="Fill" Value="{StaticResource Fundo}"/></Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="c" Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Marca" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="{StaticResource Texto}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="c" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="10,7">
          <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <Border x:Name="q" Width="18" Height="18" CornerRadius="5" BorderThickness="1.5" BorderBrush="#7F95C6" Background="Transparent" VerticalAlignment="Center" Margin="0,0,10,0">
              <TextBlock x:Name="v" Text="✓" FontSize="12" FontWeight="Bold" Foreground="{StaticResource Fundo}" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Hidden"/></Border>
            <ContentPresenter Grid.Column="1" VerticalAlignment="Center"/></Grid></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="q" Property="Background" Value="{StaticResource Destaque}"/><Setter TargetName="q" Property="BorderBrush" Value="{StaticResource Destaque}"/>
            <Setter TargetName="v" Property="Visibility" Value="Visible"/><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="c" Property="Opacity" Value="0.45"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="ItemLimpo" TargetType="ListBoxItem"><Setter Property="Focusable" Value="False"/><Setter Property="Padding" Value="4,1"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border Padding="{TemplateBinding Padding}"><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter></Style>
'@

function New-Janela([string]$Xaml) {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    return [Windows.Markup.XamlReader]::Parse($Xaml.Replace('<!--ESTILOS-->', $script:XamlEstilos))
}
$script:XmlNs = 'xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"'

function Get-XamlCartao([string]$Id, [string]$Icone, [string]$Titulo, [string]$Descricao, [bool]$Selo) {
    $s = if ($Selo) { '<Border x:Name="selo" Background="#22376B" CornerRadius="7" Padding="7,1" Margin="8,0,0,0" VerticalAlignment="Center"><TextBlock x:Name="seloTexto" Text="precisa da tarefa do sistema" FontSize="10.5" Foreground="#DCE6FB"/></Border>' } else { '' }
    return @"
<CheckBox x:Name="chk_$Id" Style="{StaticResource Chave}" Margin="0,0,0,6"><StackPanel Orientation="Horizontal">
  <TextBlock Text="$Icone" FontSize="20" Width="32" VerticalAlignment="Center" Foreground="{StaticResource Destaque}" FontFamily="Segoe UI Emoji"/>
  <StackPanel><StackPanel Orientation="Horizontal"><TextBlock Text="$Titulo" FontSize="14" FontWeight="SemiBold"/>$s</StackPanel>
  <TextBlock Text="$Descricao" FontSize="12" Foreground="{StaticResource Suave}"/></StackPanel></StackPanel></CheckBox>
"@
}

$script:LarguraBase = 654      # janela recolhida (limpeza + alça)
$script:LarguraApps = 430      # quanto a janela estica

function Show-Interface([bool]$AppsAdmin = $false, [string[]]$Preselecao = @()) {
    # $AppsAdmin: janela de administrador, só com a lista de apps do PC inteiro
    $unica = $null
    if (-not $AppsAdmin) {
        # Uma janela só por sessão
        $unica = New-Object Threading.Mutex($false, 'Local\ArrumaPC-Interface')
        try { if (-not $unica.WaitOne(0)) { return } } catch { }
    }
    Initialize-Nativo; Initialize-Pastas
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $esc = { param($t) [Security.SecurityElement]::Escape($t) }
    $cartoes = (Get-XamlCartao 'areaDeTrabalho' '🖥' 'Área de Trabalho' 'Remove tudo, recria os atalhos e alinha os ícones.' $false) +
        (Get-XamlCartao 'downloadsEDocumentos' '📁' 'Downloads e Documentos' "Arquivos e projetos parados há mais de $($cfg.Dias) dias." $false) +
        (Get-XamlCartao 'temporarios' '🧹' 'Arquivos temporários' 'Limpa a pasta Temp deste usuário.' $false) +
        (Get-XamlCartao 'sistema' '⚙' 'Limpeza do sistema' 'Área de trabalho pública, Windows\Temp e Prefetch.' $true) +
        (Get-XamlCartao 'esvaziarLixeira' '🗑' 'Esvaziar Lixeira' "Apaga de vez o que está lá há mais de $($cfg.DiasLixeira) dias." $false)

    $xaml = @"
<Window $($script:XmlNs) Title="Arruma PC" Width="$($script:LarguraBase)" Height="680" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS--></Window.Resources>
  <Border Background="{StaticResource Fundo}" CornerRadius="18" BorderBrush="{StaticResource Borda}" BorderThickness="1">
  <Grid>
   <Grid.ColumnDefinitions><ColumnDefinition x:Name="colLimpeza" Width="618"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>

   <Grid x:Name="painelLimpeza" Margin="22,0,16,18">
    <Grid.RowDefinitions><RowDefinition Height="72"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid x:Name="cabecalho" Background="Transparent">
      <StackPanel VerticalAlignment="Center"><TextBlock Text="Arruma PC" FontSize="24" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
        <TextBlock FontSize="12.5" Foreground="{StaticResource Suave}" Text="$(& $esc "$env:COMPUTERNAME  •  $env:USERNAME")"/></StackPanel>
      <Button x:Name="fechar" ToolTip="Fechar" HorizontalAlignment="Right" VerticalAlignment="Center" Width="34" Height="34" Cursor="Hand" Foreground="{StaticResource Suave}">
        <Button.Template><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="17" Background="Transparent"><TextBlock Text="✕" FontSize="14" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
    </Grid>
    <StackPanel Grid.Row="1" x:Name="cartoes">$cartoes</StackPanel>
    <StackPanel Grid.Row="2" Margin="0,4,0,8">
      <Grid Margin="0,0,0,6"><TextBlock x:Name="etapa" Text="Pronto para começar." FontSize="12.5" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis" Margin="0,0,170,0"/>
        <TextBlock x:Name="contador" Text="0 KB limpos" FontSize="13" FontWeight="Bold" Foreground="{StaticResource Destaque}" HorizontalAlignment="Right"/></Grid>
      <ProgressBar x:Name="barra"/></StackPanel>
    <Border Grid.Row="3" Background="#060E22" CornerRadius="12" BorderBrush="{StaticResource Borda}" BorderThickness="1" Padding="4">
      <ListBox x:Name="log" Background="Transparent" BorderThickness="0" Foreground="#CBD7F0" FontSize="11.5" ItemContainerStyle="{StaticResource ItemLimpo}"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingStackPanel.IsVirtualizing="True" VirtualizingStackPanel.VirtualizationMode="Recycling">
        <ListBox.Template><ControlTemplate TargetType="ListBox"><ScrollViewer x:Name="rolagem" CanContentScroll="True" Focusable="False" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer></ControlTemplate></ListBox.Template>
        <ListBox.ItemTemplate><DataTemplate><TextBlock Text="{Binding}" TextWrapping="Wrap"/></DataTemplate></ListBox.ItemTemplate>
      </ListBox></Border>
    <Grid Grid.Row="4" Margin="0,14,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="12"/><ColumnDefinition Width="1.6*"/></Grid.ColumnDefinitions>
      <Button x:Name="simular" Style="{StaticResource BotaoFraco}" Content="Simular"/>
      <Button x:Name="arrumar" Grid.Column="2" Style="{StaticResource Botao}" Content="Arrumar agora"/></Grid>
   </Grid>

   <Border Grid.Column="1" ClipToBounds="True">
    <Grid x:Name="painelApps" Width="$($script:LarguraApps)" HorizontalAlignment="Left" Visibility="Collapsed">
     <Grid Margin="10,0,16,18">
      <Grid.RowDefinitions><RowDefinition Height="72"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Grid x:Name="cabecalhoApps" Background="Transparent">
        <StackPanel VerticalAlignment="Center"><TextBlock x:Name="tituloApps" Text="Apps do PC" FontSize="20" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
          <TextBlock x:Name="totalApps" Text="" FontSize="12.5" Foreground="{StaticResource Suave}"/></StackPanel>
        <Button x:Name="fecharApps" ToolTip="Fechar" Visibility="Collapsed" HorizontalAlignment="Right" VerticalAlignment="Center" Width="34" Height="34" Cursor="Hand" Content="✕" Foreground="{StaticResource Destaque}" Background="Transparent" BorderThickness="0"/></Grid>
      <Grid Grid.Row="1" Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="8"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="6"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
        <Border Background="#060E22" CornerRadius="10" BorderBrush="{StaticResource Borda}" BorderThickness="1" Height="36"><Grid>
          <TextBlock x:Name="buscaDica" Text="Procurar app…" Foreground="#8296C2" FontSize="13" VerticalAlignment="Center" Margin="13,0" IsHitTestVisible="False"/>
          <TextBox x:Name="busca" Background="Transparent" BorderThickness="0" Foreground="White" CaretBrush="White" FontSize="13" VerticalContentAlignment="Center" Padding="8,0"/></Grid></Border>
        <Button x:Name="ordenar" Grid.Column="2" Height="36" Style="{StaticResource BotaoFraco}" FontSize="12" Content="A–Z" ToolTip="Trocar a ordem: nome ou tamanho"/>
        <Button x:Name="atualizarApps" Grid.Column="4" Height="36" Style="{StaticResource BotaoFraco}" FontSize="14" Content="↻" ToolTip="Ler os apps de novo"/></Grid>
      <ListBox x:Name="listaApps" Grid.Row="2" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemLimpo}" Margin="-4,0,0,0"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingStackPanel.IsVirtualizing="True" VirtualizingStackPanel.VirtualizationMode="Recycling">
        <ListBox.Template><ControlTemplate TargetType="ListBox"><ScrollViewer CanContentScroll="True" VirtualizingPanel.ScrollUnit="Pixel" Focusable="False" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer></ControlTemplate></ListBox.Template>
        <ListBox.ItemTemplate><DataTemplate>
          <CheckBox Style="{StaticResource Marca}" IsChecked="{Binding Marcado, Mode=TwoWay}" IsEnabled="{Binding Pode}" ToolTip="{Binding Dica}" ToolTipService.ShowOnDisabled="True" Margin="0,0,4,4">
            <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <Border Width="30" Height="30" CornerRadius="8" Background="#22376B" Margin="0,0,10,0"><TextBlock Text="{Binding Inicial}" FontWeight="Bold" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
              <StackPanel Grid.Column="1" VerticalAlignment="Center"><TextBlock Text="{Binding Nome}" FontSize="13" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                <TextBlock Text="{Binding Detalhe}" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel>
              <TextBlock Grid.Column="2" Text="{Binding TamanhoTexto}" FontSize="12" Foreground="White" VerticalAlignment="Center" Margin="8,0,0,0"/></Grid>
          </CheckBox></DataTemplate></ListBox.ItemTemplate>
      </ListBox>
      <StackPanel Grid.Row="3" Margin="0,8,0,0"><TextBlock x:Name="statusApps" FontSize="12.5" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis" Margin="0,0,0,6" Text=" "/>
        <ProgressBar x:Name="barraApps"/></StackPanel>
      <Button x:Name="desinstalar" Grid.Row="4" Margin="0,14,0,0" Style="{StaticResource Botao}" Content="Desinstalar" IsEnabled="False"/>
     </Grid></Grid></Border>

   <Button x:Name="alca" Grid.Column="2" Width="34" Cursor="Hand" ToolTip="Mostrar ou esconder os apps do PC" AutomationProperties.Name="Apps do PC">
     <Button.Template><ControlTemplate TargetType="Button">
       <Border x:Name="b" Background="{StaticResource Cartao}" CornerRadius="0,17,17,0" BorderBrush="{StaticResource Borda}" BorderThickness="1,0,0,0">
         <StackPanel VerticalAlignment="Center"><TextBlock x:Name="s" Text="{TemplateBinding Content}" FontSize="22" Foreground="White" HorizontalAlignment="Center"/>
           <TextBlock Text="Apps" FontSize="14" FontWeight="SemiBold" Foreground="White" HorizontalAlignment="Center" Margin="0,8,0,0"><TextBlock.LayoutTransform><RotateTransform Angle="90"/></TextBlock.LayoutTransform></TextBlock></StackPanel></Border>
       <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#1D3163"/></Trigger>
         <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="White"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template>›</Button>

   <Border x:Name="sobre" Grid.ColumnSpan="3" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed">
     <Border Background="{StaticResource Cartao}" BorderBrush="{StaticResource Destaque}" BorderThickness="1" CornerRadius="16" Width="420" VerticalAlignment="Center" Padding="26,22">
       <StackPanel><TextBlock x:Name="sobreTitulo" FontSize="18" FontWeight="Bold" Foreground="{StaticResource Texto}" TextWrapping="Wrap"/>
         <TextBlock x:Name="sobreNumero" FontSize="36" FontWeight="Bold" Foreground="{StaticResource Destaque}" Margin="0,6,0,0"/>
         <TextBlock x:Name="sobreTexto" FontSize="13" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,8,0,18" LineHeight="20"/>
         <Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="10"/><ColumnDefinition/></Grid.ColumnDefinitions>
           <Button x:Name="sobreNao" Style="{StaticResource BotaoFraco}" Content="Cancelar"/><Button x:Name="sobreSim" Grid.Column="2" Style="{StaticResource Botao}" Content="Continuar"/></Grid></StackPanel></Border></Border>
  </Grid></Border>
</Window>
"@
    $w = New-Janela $xaml
    $u = @{ W = $w; Cfg = $cfg; Trab = $null; TrabApps = $null; Plano = $null; Tarefas = $null; FecharAoFim = $false; Confirmando = ''
            Linhas = (New-Object 'Collections.ObjectModel.ObservableCollection[string]'); Apps = @(); PorTamanho = $false; Aberto = $false
            Admin = $AppsAdmin; Preselecao = @($Preselecao); Escolhidos = @() }
    foreach ($n in 'cabecalho', 'fechar', 'cartoes', 'etapa', 'contador', 'barra', 'log', 'simular', 'arrumar', 'sobre', 'sobreTitulo', 'sobreNumero', 'sobreTexto', 'sobreNao', 'sobreSim', 'selo', 'seloTexto',
        'colLimpeza', 'painelLimpeza', 'painelApps', 'cabecalhoApps', 'tituloApps', 'totalApps', 'fecharApps', 'busca', 'buscaDica', 'ordenar', 'atualizarApps', 'listaApps', 'statusApps', 'barraApps', 'desinstalar', 'alca') { $u[$n] = $w.FindName($n) }
    $script:UI = $u
    $u.log.ItemsSource = $u.Linhas
    foreach ($t in $script:NomesTarefas.Keys) { $w.FindName("chk_$t").IsChecked = [bool]$cfg.TarefasAuto[$t] }
    if (Test-Admin) { $u.seloTexto.Text = 'rodando como administrador' }
    elseif ($null -eq (Get-TarefaAgendada $script:TarefaReal)) {
        $u.seloTexto.Text = 'tarefa do sistema não instalada'
        $c = $w.FindName('chk_sistema'); $c.IsChecked = $false; $c.IsEnabled = $false
    }
    if (-not $cfg.MostrarApps -and -not $AppsAdmin) { $u.alca.Visibility = 'Collapsed'; $w.Width = $script:LarguraBase - 34 }
    if ($AppsAdmin) {
        $u.painelLimpeza.Visibility = 'Collapsed'; $u.alca.Visibility = 'Collapsed'
        $u.colLimpeza.Width = New-Object Windows.GridLength 0
        $u.painelApps.Visibility = 'Visible'; $u.fecharApps.Visibility = 'Visible'
        $u.tituloApps.Text = 'Apps do PC (administrador)'
        $w.Width = $script:LarguraApps + 14
        $u.Aberto = $true
        Start-EtapaApps 'apps-listar'
    }

    $u.cabecalho.Add_MouseLeftButtonDown({ try { $script:UI.W.DragMove() } catch { } })
    $u.cabecalhoApps.Add_MouseLeftButtonDown({ try { $script:UI.W.DragMove() } catch { } })
    $u.fechar.Add_Click({ $script:UI.W.Close() })
    $u.fecharApps.Add_Click({ $script:UI.W.Close() })
    $w.Add_Closing({
            param($s, $e)
            # No meio do trabalho: cancela com calma (termina o item atual) e fecha em seguida
            $u = $script:UI
            if ($u.Trab -or $u.TrabApps) {
                $e.Cancel = $true
                foreach ($t in $u.Trab, $u.TrabApps) { if ($t) { $t.Sinal.Cancelar = $true } }
                $u.FecharAoFim = $true
                $u.etapa.Text = 'Parando com segurança…'; $u.statusApps.Text = 'Parando com segurança…'
            }
        })
    $u.simular.Add_Click({ Start-Etapa 'simular' $null })
    $u.arrumar.Add_Click({
            if ($script:UI.Trab) { $script:UI.Trab.Sinal.Cancelar = $true; $script:UI.arrumar.IsEnabled = $false; $script:UI.etapa.Text = 'Cancelando…' }
            else { Start-Etapa 'planejar' $null }
        })
    $u.alca.Add_Click({ Set-PainelApps (-not $script:UI.Aberto) })
    $u.atualizarApps.Add_Click({ Start-EtapaApps 'apps-listar' })
    $u.ordenar.Add_Click({ $script:UI.PorTamanho = -not $script:UI.PorTamanho; $script:UI.ordenar.Content = $(if ($script:UI.PorTamanho) { 'Tamanho' } else { 'A–Z' }); Update-ListaApps })
    $u.busca.Add_TextChanged({ $script:UI.buscaDica.Visibility = $(if ($script:UI.busca.Text) { 'Hidden' } else { 'Visible' }); Update-ListaApps })
    $u.listaApps.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] { Update-Botoes })
    $u.desinstalar.Add_Click({
            $u = $script:UI
            if ($u.TrabApps) { $u.TrabApps.Sinal.Cancelar = $true; $u.desinstalar.IsEnabled = $false; $u.statusApps.Text = 'Parando depois do app atual…' }
            else { Request-Desinstalacao }
        })
    $u.sobreNao.Add_Click({
            $u = $script:UI
            $u.sobre.Visibility = 'Collapsed'; $u.Plano = $null
            if ($u.Confirmando -eq 'apps') { $u.statusApps.Text = 'Nenhum app foi desinstalado.' } else { $u.etapa.Text = 'Nada foi alterado.' }
            $u.Confirmando = ''
        })
    $u.sobreSim.Add_Click({
            $u = $script:UI
            $u.sobre.Visibility = 'Collapsed'
            $c = $u.Confirmando; $u.Confirmando = ''
            if ($c -eq 'limpeza') { Start-Etapa 'executar' $u.Plano }
            elseif ($c -eq 'apps') { Start-EtapaApps 'apps-desinstalar' }
        })

    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(100)
    $rel.Add_Tick({
            try { Update-Interface } catch { $script:UI.etapa.Text = $_.Exception.Message }
            try { Update-PainelApps } catch { $script:UI.statusApps.Text = $_.Exception.Message }
        })
    $rel.Start()
    [void]$w.ShowDialog()
    $rel.Stop()
    if ($unica) { try { $unica.ReleaseMutex() } catch { } }
}

function Update-Botoes {
    # Um lugar só decide o que pode ser clicado (limpeza e desinstalação nunca ao mesmo tempo)
    $u = $script:UI
    $limpando = [bool]$u.Trab
    $apps = [bool]$u.TrabApps
    $desinst = $apps -and $u.TrabApps.Etapa -eq 'apps-desinstalar'
    $u.cartoes.IsEnabled = -not $limpando -and -not $desinst
    $u.simular.IsEnabled = -not $limpando -and -not $desinst
    $u.arrumar.IsEnabled = -not $desinst
    $u.arrumar.Content = $(if ($limpando) { 'Cancelar' } else { 'Arrumar agora' })
    $n = 0; $b = [long]0
    foreach ($a in $u.Apps) { if ($a.Marcado) { $n++; $b += $a.Bytes } }
    $u.atualizarApps.IsEnabled = -not $apps
    $u.listaApps.IsEnabled = -not $apps
    $u.desinstalar.IsEnabled = $desinst -or (-not $apps -and -not $limpando -and $n -gt 0)
    $u.desinstalar.Content = $(if ($desinst) { 'Parar' } elseif ($n) { "Desinstalar ($n)" } else { 'Desinstalar' })
    if (-not $apps) {
        $u.statusApps.Text = $(if ($n) { "Selecionados: $n" + $(if ($b) { "  •  ≈ $(Format-Tamanho $b)" }) } else { 'Marque os apps que quer desinstalar.' })
    }
}

# ---------- gaveta lateral ----------
function Set-PainelApps([bool]$Abrir) {
    # Estica a janela para a direita. Se não couber na tela, ela anda um pouco para a esquerda.
    $u = $script:UI; $w = $u.W
    $u.Aberto = $Abrir
    $u.alca.Content = $(if ($Abrir) { '‹' } else { '›' })
    $tela = [Windows.SystemParameters]::WorkArea
    $extra = [math]::Min($script:LarguraApps, $tela.Width - $script:LarguraBase)
    $u.painelApps.Width = $extra
    $alvo = $(if ($Abrir) { $script:LarguraBase + $extra } else { $script:LarguraBase })
    if ($Abrir) {
        $u.painelApps.Visibility = 'Visible'
        # só desloca se a janela estiver na tela principal
        if ($w.Left -ge $tela.Left -and $w.Left -lt $tela.Right -and $w.Left + $alvo -gt $tela.Right) { Start-Deslize $w ([Windows.Window]::LeftProperty) $w.Left ([math]::Max($tela.Left, $tela.Right - $alvo)) $null }
    }
    # Só lê os apps depois que a gaveta terminou de abrir, para a animação não engasgar
    $fim = {
        $u = $script:UI
        if (-not $u.Aberto) { $u.painelApps.Visibility = 'Collapsed' }
        elseif (-not $u.Apps.Count -and -not $u.TrabApps) { Start-EtapaApps 'apps-listar' }
    }
    # Desenha o painel antes e só então anima, para a primeira abertura também ser suave
    $w.UpdateLayout()
    $u.Pendente = @{ Alvo = $alvo; Fim = $fim }
    [void]$w.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ContextIdle, [Action] {
            $p = $script:UI.Pendente
            if ($p) { $script:UI.Pendente = $null; Start-Deslize $script:UI.W ([Windows.FrameworkElement]::WidthProperty) $script:UI.W.ActualWidth $p.Alvo $p.Fim }
        })
}
function Start-Deslize($Janela, $Propriedade, [double]$De, [double]$Para, $AoTerminar) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation
    $a.From = $De; $a.To = $Para
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(280))
    $a.EasingFunction = New-Object Windows.Media.Animation.CubicEase
    # No fim, fixa o valor e solta a animação. Se outra já começou (clique duplo), não faz nada.
    $estado = $script:UI; $chave = "alvo$($Propriedade.Name)"
    $estado[$chave] = $Para
    $a.Add_Completed({
            if ($estado[$chave] -ne $Para) { return }
            $Janela.SetValue($Propriedade, $Para)
            $Janela.BeginAnimation($Propriedade, $null)
            if ($AoTerminar) { & $AoTerminar }
        }.GetNewClosure())
    $Janela.BeginAnimation($Propriedade, $a)
}

function Update-ListaApps {
    $u = $script:UI
    $f = $u.busca.Text.Trim()
    $l = @($u.Apps | Where-Object { -not $f -or $_.Nome.IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0 -or $_.Detalhe.IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0 })
    $l = @(if ($u.PorTamanho) { $l | Sort-Object @{ e = 'Bytes'; Descending = $true }, Nome } else { $l | Sort-Object Nome })
    # Vetor tipado: sem o "embrulho" do PowerShell, senão o WPF não percebe as marcações
    $u.listaApps.ItemsSource = [ArrumaPC.App[]]$l
    $u.totalApps.Text = "$($u.Apps.Count) apps" + $(if ($f) { "  •  $($l.Count) encontrados" })
}

function Start-EtapaApps([string]$Etapa) {
    $u = $script:UI
    if ($u.TrabApps) { return }
    if ($Etapa -eq 'apps-desinstalar' -and $u.Trab) { return }
    $u.barraApps.Value = 0; $u.barraApps.IsIndeterminate = $true
    $u.statusApps.Text = $(if ($Etapa -eq 'apps-listar') { 'Lendo os apps do PC…' } else { 'Começando…' })
    $u.TrabApps = Start-Trabalho $Etapa ([string[]]$u.Escolhidos) $u.Admin
    $u.TrabApps.Etapa = $Etapa
    Update-Botoes
}

function Request-Desinstalacao {
    $u = $script:UI
    $sel = @($u.Apps | Where-Object { $_.Marcado -and $_.Pode })
    if (-not $sel.Count) { return }
    $u.Escolhidos = @($sel | ForEach-Object { $_.Id })
    # Só apps do PC inteiro e sem admin: quem confirma é a janela de administrador (evita confirmar duas vezes)
    if (-not (Test-Admin) -and -not @($sel | Where-Object { $_.Escopo -ne 'maquina' }).Count) { Start-EtapaApps 'apps-desinstalar'; return }
    $b = [long]0; foreach ($a in $sel) { $b += $a.Bytes }
    $u.Confirmando = 'apps'
    $u.sobreTitulo.Text = $(if ($sel.Count -eq 1) { 'Desinstalar este app?' } else { "Desinstalar $($sel.Count) apps?" })
    $u.sobreNumero.Text = "≈ $(Format-Tamanho $b)"
    $u.sobreNumero.Visibility = $(if ($b) { 'Visible' } else { 'Collapsed' })
    $l = @($sel | Select-Object -First 10 | ForEach-Object { "• $($_.Nome)" })
    if ($sel.Count -gt 10) { $l += "…e mais $($sel.Count - 10)" }
    $l += ''
    $jan = @($sel | Where-Object { -not $_.Silencioso }).Count
    if ($jan) { $l += "$jan abre(m) o próprio desinstalador: siga a janela." }
    if (-not (Test-Admin) -and @($sel | Where-Object { $_.Escopo -eq 'maquina' }).Count) { $l += 'O Windows vai pedir administrador uma vez para os apps do PC inteiro.' }
    $l += 'Não dá para desfazer. Feche os apps antes.'
    $u.sobreTexto.Text = $l -join "`n"
    $u.sobreNao.Visibility = 'Visible'; $u.sobreSim.Content = 'Desinstalar'
    $u.sobre.Visibility = 'Visible'
}

function Update-PainelApps {
    $u = $script:UI
    if (-not $u.TrabApps) { return }
    Read-Trabalho $u.TrabApps {
        param($m)
        switch ($m.Tipo) {
            'log'       { $script:UI.Linhas.Add($m.Texto) }
            'etapa'     { $script:UI.statusApps.Text = $m.Texto }
            'progresso' { $script:UI.barraApps.IsIndeterminate = $false; $script:UI.barraApps.Maximum = $m.Maximo; $script:UI.barraApps.Value = $m.Valor }
        }
    }
    if (-not $u.TrabApps.Fim) { return }
    $f = $u.TrabApps.Fim; $etapa = $u.TrabApps.Etapa
    Close-Trabalho $u.TrabApps
    $u.TrabApps = $null
    $u.barraApps.IsIndeterminate = $false; $u.barraApps.Value = 0
    if ($u.FecharAoFim) { if (-not $u.Trab) { $u.W.Close() }; return }
    if ($f.Apps) {
        # Mantém marcado o que já estava (ao atualizar a lista)
        $marc = @{}; foreach ($a in $u.Apps) { if ($a.Marcado -and $etapa -eq 'apps-listar') { $marc[$a.Id] = 1 } }
        foreach ($i in $u.Preselecao) { $marc[$i] = 1 }
        $u.Preselecao = @()
        $u.Apps = @($f.Apps)
        foreach ($a in $u.Apps) { if ($a.Pode -and $marc.ContainsKey($a.Id)) { $a.Marcado = $true } }
        Update-ListaApps
    }
    Update-Botoes
    if (-not $f.Ok) { Show-Aviso 'Não deu para continuar' '' $f.Erro; return }
    if ($etapa -eq 'apps-desinstalar') {
        $bons = @($f.Resultados | Where-Object { $_.Ok })
        $b = [long]0; foreach ($r in $bons) { $b += $r.Bytes }
        $t = @($f.Resultados | Select-Object -First 12 | ForEach-Object { "$(if ($_.Ok) { '✔' } else { '✖' }) $($_.Nome): $($_.Texto)" })
        if (@($f.Resultados).Count -gt 12) { $t += '…o resto está no log.' }
        if (-not $t) { $t = @('Nenhum app foi desinstalado.') }
        Show-Aviso "Desinstalados: $($bons.Count) de $(@($u.Escolhidos).Count)" $(if ($b) { "≈ $(Format-Tamanho $b)" } else { '' }) ($t -join "`n")
        $u.Escolhidos = @()
    } elseif ($u.Admin -and @($u.Apps | Where-Object { $_.Marcado }).Count) { Request-Desinstalacao }
}

# ---------- limpeza ----------
function Start-Etapa([string]$Etapa, $Plano) {
    $u = $script:UI
    if ($u.Trab -or ($u.TrabApps -and $u.TrabApps.Etapa -eq 'apps-desinstalar')) { return }
    if ($Etapa -ne 'executar') {
        $u.Tarefas = @{}
        foreach ($t in $script:NomesTarefas.Keys) { $u.Tarefas[$t] = [bool]$u.W.FindName("chk_$t").IsChecked }
        if (@($u.Tarefas.Values | Where-Object { $_ }).Count -eq 0) { $u.etapa.Text = 'Ligue pelo menos uma tarefa.'; return }
        $u.Linhas.Clear()
    }
    $u.contador.Text = '0 KB limpos'
    $u.barra.Value = 0; $u.barra.IsIndeterminate = ($Etapa -ne 'executar')
    $u.etapa.Text = 'Começando…'
    $u.Trab = Start-Trabalho $Etapa $u.Tarefas $Plano
    Update-Botoes
}

function Update-Interface {
    $u = $script:UI
    $linhas = $u.Linhas.Count
    if ($linhas -ne $u.UltimaLinha) { $u.UltimaLinha = $linhas; $r = $u.log.Template.FindName('rolagem', $u.log); if ($r) { $r.ScrollToEnd() } }
    if (-not $u.Trab) { return }
    Read-Trabalho $u.Trab {
        param($m)
        switch ($m.Tipo) {
            'log'       { if ($script:UI.Linhas.Count -ge 4000) { $script:UI.Linhas.RemoveAt(0) }; $script:UI.Linhas.Add($m.Texto) }
            'etapa'     { $script:UI.etapa.Text = $m.Texto }
            'progresso' { $script:UI.barra.IsIndeterminate = $false; $script:UI.barra.Maximum = $m.Maximo; $script:UI.barra.Value = $m.Valor }
            'contador'  { $script:UI.contador.Text = "$(Format-Tamanho $m.Bytes) limpos" }
        }
    }
    if ($u.Linhas.Count -ge 4000) { $u.UltimaLinha = 0 }
    if (-not $u.Trab.Fim) { return }

    $f = $u.Trab.Fim; $cancelado = $u.Trab.Sinal.Cancelar
    Close-Trabalho $u.Trab
    $u.Trab = $null
    $u.barra.IsIndeterminate = $false
    Update-Botoes
    if ($u.FecharAoFim) { if (-not $u.TrabApps) { $u.W.Close() }; return }
    if (-not $f.Ok) { Show-Aviso 'Não deu para continuar' '' $f.Erro; return }
    if ($cancelado -and $f.Etapa -ne 'executar') { $u.etapa.Text = 'Cancelado. Nada foi alterado.'; return }
    switch ($f.Etapa) {
        'simular' {
            $u.barra.Value = $u.barra.Maximum
            $u.etapa.Text = 'Simulação terminada: nada foi alterado.'
            $u.contador.Text = "limparia $(Format-Tamanho $f.Plano.BytesTotal)"
        }
        'planejar' { Show-Confirmacao $f.Plano }
        'executar' {
            $u.etapa.Text = 'Tudo pronto!'
            $u.contador.Text = "$(Format-Tamanho (Get-TotalLimpo $f.Resumo)) limpos"
            $t = @((Get-TextoResumo $f.Resumo) | Select-Object -Skip 1 | ForEach-Object { $_.Trim() })
            if ($f.Resumo.Avisos.Count) { $t += @($f.Resumo.Avisos | Select-Object -First 3 | ForEach-Object { "⚠ $_" }) }
            Show-Aviso $(if ($cancelado) { 'Parado no meio. Já foram limpos:' } else { "Pronto! Itens limpos: $($f.Resumo.Removidos)" }) (Format-Tamanho (Get-TotalLimpo $f.Resumo)) ($t -join "`n")
        }
    }
}

function Show-Aviso([string]$Titulo, [string]$Numero, [string]$Texto) {
    $u = $script:UI
    $u.Confirmando = ''
    $u.sobreTitulo.Text = $Titulo; $u.sobreNumero.Text = $Numero; $u.sobreTexto.Text = $Texto
    $u.sobreNumero.Visibility = $(if ($Numero) { 'Visible' } else { 'Collapsed' })
    $u.sobreNao.Visibility = 'Hidden'; $u.sobreSim.Content = 'OK'
    $u.sobre.Visibility = 'Visible'
}

function Show-Confirmacao($Plano) {
    $u = $script:UI
    $u.Plano = $Plano; $u.Confirmando = 'limpeza'
    $u.sobreTitulo.Text = "Isso vai mover $($Plano.Itens.Count) itens para a Lixeira. Continuar?"
    if (-not $u.Cfg.UsarLixeira) { $u.sobreTitulo.Text = "Isso vai APAGAR DE VEZ $($Plano.Itens.Count) itens. Continuar?" }
    $u.sobreNumero.Text = "≈ $(Format-Tamanho $Plano.BytesTotal)"
    $l = @()
    if ($u.Tarefas.temporarios) { $l += "Apagados de vez: $($Plano.TempArquivos) arquivos temporários ($(Format-Tamanho $Plano.TempBytes))." }
    if ($u.Tarefas.sistema) { $l += "Parte do sistema: $($Plano.SisItens) itens ($(Format-Tamanho $Plano.SisBytes))." }
    if ($u.Tarefas.esvaziarLixeira) { $l += "Lixeira: $($Plano.LixeiraItens) itens antigos apagados de vez ($(Format-Tamanho $Plano.LixeiraBytes))." }
    if ($Plano.Mantidos) { $l += "$($Plano.Mantidos) projetos em uso ficam onde estão." }
    if (-not $l) { $l = @('A lista completa está no log, atrás desta janela.') }
    $u.sobreTexto.Text = $l -join "`n"
    $u.sobreNumero.Visibility = 'Visible'; $u.sobreNao.Visibility = 'Visible'; $u.sobreSim.Content = 'Continuar'
    $u.sobre.Visibility = 'Visible'
    $u.etapa.Text = 'Esperando sua confirmação.'
}

function Show-Auto {
    # Janelinha discreta no canto inferior direito. Não rouba o foco de quem está usando o PC.
    $seg = 10
    $xaml = @"
<Window $($script:XmlNs) Title="Arruma PC" Width="360" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" Topmost="True" ShowActivated="False" ShowInTaskbar="False" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS--></Window.Resources>
  <Border Background="{StaticResource Fundo}" CornerRadius="16" BorderBrush="{StaticResource Destaque}" BorderThickness="1" Padding="20,16" Margin="6">
    <StackPanel>
      <TextBlock x:Name="titulo" Text="Arrumando o PC… 🧹" FontSize="17" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
      <TextBlock x:Name="contador" Text="0 KB limpos" FontSize="22" FontWeight="Bold" Foreground="{StaticResource Destaque}" Margin="0,4,0,0"/>
      <TextBlock x:Name="etapa" Text="Começando…" FontSize="12" Foreground="{StaticResource Suave}" Margin="0,4,0,10" TextTrimming="CharacterEllipsis"/>
      <ProgressBar x:Name="barra" IsIndeterminate="True"/>
    </StackPanel></Border>
</Window>
"@
    $w = New-Janela $xaml
    $script:UI = @{ W = $w; Trab = $null; Fechar = $null }
    foreach ($n in 'titulo', 'contador', 'etapa', 'barra') { $script:UI[$n] = $w.FindName($n) }
    $w.Add_SizeChanged({
            $a = [Windows.SystemParameters]::WorkArea
            $script:UI.W.Left = $a.Right - $script:UI.W.ActualWidth - 8
            $script:UI.W.Top = $a.Bottom - $script:UI.W.ActualHeight - 8
        })
    try { $j = [IO.File]::ReadAllText((Join-Path $script:PastaScript 'config.json')) | ConvertFrom-Json; $seg = Get-Inteiro $j 'segundosResumoAuto' 10 1 600 } catch { }
    $script:UI.Segundos = $seg
    $script:UI.Trab = Start-Trabalho 'tudo' $null $null
    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(120)
    $rel.Add_Tick({
            $u = $script:UI
            if ($u.Fechar) { if ((Get-Date) -ge $u.Fechar) { $u.W.Close() }; return }
            Read-Trabalho $u.Trab {
                param($m)
                switch ($m.Tipo) {
                    'etapa'     { $script:UI.etapa.Text = $m.Texto }
                    'progresso' { $script:UI.barra.IsIndeterminate = $false; $script:UI.barra.Maximum = $m.Maximo; $script:UI.barra.Value = $m.Valor }
                    'contador'  { $script:UI.contador.Text = "$(Format-Tamanho $m.Bytes) limpos" }
                }
            }
            if (-not $u.Trab.Fim) { return }
            $f = $u.Trab.Fim
            Close-Trabalho $u.Trab
            $u.barra.Visibility = 'Collapsed'
            $u.etapa.TextWrapping = 'Wrap'
            if ($f.Ok) {
                $r = $f.Resumo
                $u.titulo.Text = 'PC arrumado! ✨'
                $u.contador.Text = "$(Format-Tamanho (Get-TotalLimpo $r)) limpos"
                $l = @((Get-TextoResumo $r) | Select-Object -Skip 1 | ForEach-Object { $_.Trim() })
                if ($r.Avisos.Count) { $l += "⚠ $($r.Avisos[0])" }
                $u.etapa.Text = $l -join "`n"
            } else {
                $u.titulo.Text = 'Não deu para arrumar'
                $u.contador.Visibility = 'Collapsed'
                $u.etapa.Text = $f.Erro
            }
            $u.Fechar = (Get-Date).AddSeconds($u.Segundos)
        })
    $rel.Start()
    [void]$w.ShowDialog()
    $rel.Stop()
}

# =====================================================================
#  10. INSTALAR / DESINSTALAR (precisam de admin)
# =====================================================================
$script:ArquivosUso = 'ArrumaPC.bat', 'ArrumaPC.ps1', 'config.json', 'README.md'
$script:ArquivosTodos = $script:ArquivosUso + @('Instalar.bat', 'Desinstalar.bat')
$script:LnkMenu = Join-Path ([Environment]::GetFolderPath('CommonPrograms')) 'Arruma PC.lnk'

function Get-XmlTarefa([string]$Modo) {
    $ps = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sc = Join-Path $env:ProgramFiles 'ArrumaPC\ArrumaPC.ps1'
    return @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Author>ArrumaPC</Author><Description>Parte do sistema do ArrumaPC. Alvos fixos, sem parametros.</Description></RegistrationInfo>
  <Triggers/>
  <Principals><Principal id="P"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>true</Enabled><Hidden>true</Hidden>
    <ExecutionTimeLimit>PT30M</ExecutionTimeLimit>
  </Settings>
  <Actions Context="P"><Exec><Command>$ps</Command>
    <Arguments>-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "$sc" $Modo</Arguments></Exec></Actions>
</Task>
"@
}
# SYSTEM e Administradores: tudo. Usuários comuns: só ler e EXECUTAR (não alterar).
$script:SddlTarefa = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;BU)'

function Get-DestinoInstalacao([string]$Texto) {
    $d = Resolve-Pasta $Texto
    if (-not $d -or $d -notmatch '\\ArrumaPC[^\\]*$') { throw "pastaInstalacao inválida no config (o nome da última pasta precisa começar com ArrumaPC): '$Texto'" }
    foreach ($x in @($script:Pastas.Windows, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($x -and [ArrumaPC.Nativo]::Dentro($d, $x)) { throw "pastaInstalacao não pode ficar em '$x'" }
    }
    foreach ($x in @($d, (Join-Path $d 'logs'))) {
        $e = [ArrumaPC.Nativo]::Ver($x)
        if ($e -and $e.EhLink) { throw "'$x' é um atalho de pasta (junction). Apague-o antes de instalar." }
    }
    return $d
}

function Invoke-Icacls([string[]]$Parametros) {
    $saida = & "$env:SystemRoot\System32\icacls.exe" @Parametros
    if ($LASTEXITCODE -ne 0) { throw "icacls falhou ($LASTEXITCODE): $($saida -join ' ')" }
}

function Install-ArrumaPC {
    if (-not (Test-Admin)) { throw 'Precisa ser administrador.' }
    Initialize-Nativo; Initialize-Pastas
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $dest = Get-DestinoInstalacao $cfg.PastaInstalacao
    $prot = $script:Pastas.Protegida
    # A pasta Pública pode ter sido alterada por um aluno: nunca promover os arquivos dela a SYSTEM
    if ($script:PastaScript -ieq $dest) { throw "Rode o Instalar.bat pelo pendrive (ou de '$prot'), não de '$dest'." }

    Write-Host "`n  Instalando o ArrumaPC…`n"
    # 1) Cópia protegida (só admin escreve): é ela que o SYSTEM executa
    [void][IO.Directory]::CreateDirectory($prot)
    if ($script:PastaScript -ine $prot) {
        foreach ($f in $script:ArquivosTodos) { Copy-Item -LiteralPath (Join-Path $script:PastaScript $f) -Destination (Join-Path $prot $f) -Force }
    }
    foreach ($s in 'estado', 'quarentena') { [void][IO.Directory]::CreateDirectory((Join-Path $prot $s)) }
    [IO.File]::WriteAllText((Join-Path $prot 'instalacao.json'), (@{ destino = $dest } | ConvertTo-Json))
    Write-Host "  [ok] Cópia protegida em $prot"

    # 2) Pasta de uso: alunos leem e executam, só escrevem em logs\
    [void][IO.Directory]::CreateDirectory($dest)
    Invoke-Icacls @($dest, '/setowner', '*S-1-5-32-544', '/Q')
    Invoke-Icacls @($dest, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', '*S-1-5-32-545:(OI)(CI)RX', '/Q')
    foreach ($f in $script:ArquivosUso) {
        $a = Join-Path $dest $f
        if ([IO.File]::Exists($a)) { [IO.File]::SetAttributes($a, 'Normal'); [IO.File]::Delete($a) }
        Copy-Item -LiteralPath (Join-Path $script:PastaScript $f) -Destination $a
    }
    $logs = Join-Path $dest 'logs'
    [void][IO.Directory]::CreateDirectory($logs)
    Invoke-Icacls @($logs, '/grant', '*S-1-5-32-545:(OI)(CI)M', '/Q')
    Write-Host "  [ok] Programa em $dest"

    # 3) Tarefas agendadas
    $s = New-Object -ComObject Schedule.Service
    $s.Connect()
    $raiz = $s.GetFolder('\')
    [void]$raiz.RegisterTask($script:TarefaReal, (Get-XmlTarefa '/sistema'), 6, $null, $null, 5, $script:SddlTarefa)
    [void]$raiz.RegisterTask($script:TarefaSimular, (Get-XmlTarefa '/sistema-simular'), 6, $null, $null, 5, $script:SddlTarefa)
    Write-Host "  [ok] Tarefas agendadas: $($script:TarefaReal) e $($script:TarefaSimular)"

    # 4) Atalho no Menu Iniciar com tecla de atalho (só ABRE a interface)
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($script:LnkMenu)
    $l.TargetPath = Join-Path $script:Pastas.Windows 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $l.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $dest 'ArrumaPC.ps1')`""
    $l.WorkingDirectory = $dest
    $l.WindowStyle = 7
    $l.IconLocation = "$(Join-Path $script:Pastas.Windows 'System32\cleanmgr.exe'),0"
    $l.Description = 'Abre o Arruma PC'
    try { $l.Hotkey = $cfg.TeclaDeAtalho } catch { Write-Host "  [!] Tecla de atalho inválida no config: $($cfg.TeclaDeAtalho)" }
    $l.Save()
    Write-Host "  [ok] Menu Iniciar: Arruma PC ($($cfg.TeclaDeAtalho))"
    Write-Host "`n  Pronto! Se a tecla de atalho não responder já, saia da conta e entre de novo.`n"
}

function Uninstall-ArrumaPC {
    if (-not (Test-Admin)) { throw 'Precisa ser administrador.' }
    Initialize-Nativo; Initialize-Pastas
    $prot = $script:Pastas.Protegida
    $dest = 'C:\Users\Public\ArrumaPC'
    try { $dest = ([IO.File]::ReadAllText((Join-Path $prot 'instalacao.json')) | ConvertFrom-Json).destino } catch { }
    $dest = Get-DestinoInstalacao $dest

    Write-Host "`n  Removendo o ArrumaPC…`n"
    $s = New-Object -ComObject Schedule.Service
    $s.Connect()
    foreach ($t in $script:TarefaReal, $script:TarefaSimular) {
        try { $s.GetFolder('\').DeleteTask($t, 0); Write-Host "  [ok] Tarefa removida: $t" } catch { Write-Host "  [-] Tarefa não existia: $t" }
    }
    if ([IO.File]::Exists($script:LnkMenu)) { [IO.File]::Delete($script:LnkMenu); Write-Host '  [ok] Atalho do Menu Iniciar removido' }

    # Só apaga os arquivos que o instalador criou (lista fixa), nunca a pasta inteira às cegas
    foreach ($p in @($dest, $prot)) {
        if (-not [IO.Directory]::Exists($p)) { continue }
        foreach ($f in ($script:ArquivosTodos + 'instalacao.json')) {
            $a = Join-Path $p $f
            if ([IO.File]::Exists($a)) { try { [IO.File]::Delete($a) } catch { Write-Host "  [!] Não consegui apagar $a" } }
        }
        foreach ($sub in 'logs', 'estado') {
            $e = [ArrumaPC.Nativo]::Ver((Join-Path $p $sub))
            if ($e -and -not $e.EhLink) { [void][ArrumaPC.Nativo]::Apagar($e, $p, [DateTime]::MaxValue, (New-Object ArrumaPC.Limpeza), $false) }
        }
        $q = Join-Path $p 'quarentena'
        if ([IO.Directory]::Exists($q)) { try { [IO.Directory]::Delete($q, $false) } catch { Write-Host "  [!] A quarentena tem arquivos e foi mantida: $q" } }
        try { [IO.Directory]::Delete($p, $false); Write-Host "  [ok] Pasta removida: $p" } catch { Write-Host "  [-] Pasta mantida (ainda tem algo dentro): $p" }
    }
    Write-Host "`n  Pronto.`n"
}

# =====================================================================
#  11. INÍCIO
# =====================================================================
$modo = ''
foreach ($a in @($Argumentos)) { if ($a -match '^[/-]') { $modo = $a.Substring(1).ToLowerInvariant(); break } }
if ($modo -eq 'funcoes') { return }

try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false) } catch { }

switch ($modo) {
    '' {
        try { Show-Interface }
        catch {
            Add-Type -AssemblyName PresentationFramework
            [void][Windows.MessageBox]::Show($_.Exception.Message, 'Arruma PC', 'OK', 'Warning')
            exit 1
        }
    }
    'auto' { Show-Auto }
    'apps-admin' {
        # Janela de administrador: só recebe identificadores de apps do HKLM e confirma de novo
        try {
            if (-not (Test-Admin)) { throw 'Esta janela precisa de administrador.' }
            Show-Interface $true (ConvertFrom-IdsApps $Argumentos)
        } catch {
            Add-Type -AssemblyName PresentationFramework
            [void][Windows.MessageBox]::Show($_.Exception.Message, 'Arruma PC', 'OK', 'Warning')
            exit 1
        }
    }
    'silencioso' { $f = Invoke-Trabalho 'tudo' $null $null $null $null $false; if (-not $f.Ok) { exit 1 } }
    'simular' { $f = Invoke-Trabalho 'simular' $null $null $null $null $true; Write-Host "`nLog: $($f.Log)"; if (-not $f.Ok) { exit 1 } }
    'sistema' { Invoke-ModoSistema $false }
    'sistema-simular' { Invoke-ModoSistema $true }
    { $_ -in 'instalar', 'desinstalar' } {
        try { if ($modo -eq 'instalar') { Install-ArrumaPC } else { Uninstall-ArrumaPC } }
        catch { Write-Host "`n  ERRO: $($_.Exception.Message)`n" -ForegroundColor Red; exit 1 }
    }
    default {
        Write-Host 'Uso: ArrumaPC.bat            abre a interface'
        Write-Host '     ArrumaPC.bat /auto       arruma sozinho (Veyon), com janelinha de progresso'
        Write-Host '     ArrumaPC.bat /silencioso arruma sozinho, sem janela'
        Write-Host '     ArrumaPC.bat /simular    só mostra o que faria'
        if ($modo -notin 'ajuda', '?') { exit 2 }
    }
}
