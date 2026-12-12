using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Collections.Generic;

public static class Monet {
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int cx, cy; }
    [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItemImageFactory { [PreserveSig] int GetImage(SIZE size, int flags, out IntPtr phbm); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateItemFromParsingName(string path, IntPtr pbc, ref Guid riid,
        [MarshalAs(UnmanagedType.Interface)] out IShellItemImageFactory ppv);
    [StructLayout(LayoutKind.Sequential)] struct BITMAP { public int bmType, bmWidth, bmHeight, bmWidthBytes; public ushort bmPlanes, bmBitsPixel; public IntPtr bmBits; }
    [DllImport("gdi32.dll")] static extern int GetObject(IntPtr h, int c, out BITMAP bm);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
    [DllImport("dwmapi.dll")] static extern int DwmGetColorizationColor(out uint c, out bool opaque);

    public static uint AccentArgb() { uint c; bool o; DwmGetColorizationColor(out c, out o); return c; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr hWnd, int msg, IntPtr wParam, string lParam, int flags, int timeout, out IntPtr result);

    // Define a cor de destaque do Windows a partir de uma matiz (como o Monet faz no Android).
    // Devolve false se já era essa cor (evita reagir à própria mudança).
    public static bool SetWindowsAccent(double hue, double chroma) {
        double s = 0.62 * chroma;
        double[] ls = { 0.86, 0.76, 0.63, 0.50, 0.40, 0.31, 0.22, 0.15 };
        var pal = new byte[32];
        for (int i = 0; i < 8; i++) { var c = Hsl(hue, s, ls[i]); pal[i * 4] = c.R; pal[i * 4 + 1] = c.G; pal[i * 4 + 2] = c.B; pal[i * 4 + 3] = 0; }
        var acc = Hsl(hue, s, ls[3]); var start = Hsl(hue, s, ls[5]); var menu = Hsl(hue, s, ls[4]);
        Func<Color, int> abgr = c => unchecked((int)(0xFF000000u | ((uint)c.B << 16) | ((uint)c.G << 8) | c.R));
        using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Explorer\Accent")) {
            var cur = k.GetValue("AccentColorMenu");
            if (cur is int && (int)cur == abgr(menu)) return false;
            k.SetValue("AccentPalette", pal, Microsoft.Win32.RegistryValueKind.Binary);
            k.SetValue("AccentColorMenu", abgr(menu), Microsoft.Win32.RegistryValueKind.DWord);
            k.SetValue("StartColorMenu", abgr(start), Microsoft.Win32.RegistryValueKind.DWord);
        }
        using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\DWM")) {
            k.SetValue("AccentColor", abgr(acc), Microsoft.Win32.RegistryValueKind.DWord);
            k.SetValue("ColorizationColor", unchecked((int)(0xC4000000u | ((uint)acc.R << 16) | ((uint)acc.G << 8) | acc.B)), Microsoft.Win32.RegistryValueKind.DWord);
            k.SetValue("ColorizationAfterglow", unchecked((int)(0xC4000000u | ((uint)acc.R << 16) | ((uint)acc.G << 8) | acc.B)), Microsoft.Win32.RegistryValueKind.DWord);
        }
        using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(@"Control Panel\Desktop")) {
            k.SetValue("AutoColorization", "0");
        }
        IntPtr r;
        SendMessageTimeout((IntPtr)0xffff, 0x001A, IntPtr.Zero, "ImmersiveColorSet", 0x0002, 3000, out r);
        return true;
    }

    static int[] Read(Bitmap b) {
        var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var px = new int[b.Width * b.Height]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d); return px;
    }
    static Bitmap Write(int[] px, int w, int h) {
        var b = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var d = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(px, 0, d.Scan0, px.Length); b.UnlockBits(d); return b;
    }

    // Ícone do app em alta resolução, com transparência
    public static Bitmap GetIcon(string parsingName, int size) {
        Guid iid = typeof(IShellItemImageFactory).GUID;
        IShellItemImageFactory f;
        SHCreateItemFromParsingName(parsingName, IntPtr.Zero, ref iid, out f);
        IntPtr hbm;
        int hr = f.GetImage(new SIZE { cx = size, cy = size }, 0x1 | 0x4, out hbm);
        if (hr != 0) throw new Exception("GetImage 0x" + hr.ToString("X"));
        try {
            BITMAP bm; GetObject(hbm, Marshal.SizeOf(typeof(BITMAP)), out bm);
            int w = bm.bmWidth, h = Math.Abs(bm.bmHeight);
            var raw = new byte[bm.bmWidthBytes * h]; Marshal.Copy(bm.bmBits, raw, 0, raw.Length);
            var px = new int[w * h];
            for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
                int i = y * bm.bmWidthBytes + x * 4;
                int a = raw[i + 3], b = raw[i], g = raw[i + 1], r = raw[i + 2];
                if (a > 0 && a < 255) { r = Math.Min(255, r * 255 / a); g = Math.Min(255, g * 255 / a); b = Math.Min(255, b * 255 / a); }
                int yy = bm.bmHeight > 0 ? h - 1 - y : y;
                px[yy * w + x] = (a << 24) | (r << 16) | (g << 8) | b;
            }
            return Write(px, w, h);
        } finally { DeleteObject(hbm); }
    }

    // Matiz dominante [0] e intensidade de cor [1] de uma imagem
    public static double[] DominantHue(string path) {
        using (var src = new Bitmap(path))
        using (var sm = new Bitmap(src, 96, 54)) {
            var px = Read(sm); var bins = new double[36]; double total = 0, n = 0;
            foreach (int p in px) {
                var c = Color.FromArgb(p);
                double s = c.GetSaturation(), l = c.GetBrightness();
                double wgt = s * (1 - Math.Abs(l - 0.5) * 2); n++;
                if (wgt <= 0.05) continue;
                bins[((int)c.GetHue() / 10) % 36] += wgt; total += wgt;
            }
            int best = 0; double bv = -1;
            for (int i = 0; i < 36; i++) { double v = bins[i] + 0.5 * (bins[(i + 35) % 36] + bins[(i + 1) % 36]); if (v > bv) { bv = v; best = i; } }
            return new double[] { best * 10 + 5, n > 0 ? total / n : 0 };
        }
    }

    // Até 'count' matizes bem diferentes entre si (>= 35°), do mais forte ao mais fraco (sugestões de cor)
    public static double[] TopHues(string path, int count) {
        using (var src = new Bitmap(path))
        using (var sm = new Bitmap(src, 96, 54)) {
            var px = Read(sm); var bins = new double[36];
            foreach (int p in px) {
                var c = Color.FromArgb(p);
                double s = c.GetSaturation(), l = c.GetBrightness();
                double wgt = s * (1 - Math.Abs(l - 0.5) * 2);
                if (wgt <= 0.05) continue;
                bins[((int)c.GetHue() / 10) % 36] += wgt;
            }
            var sm3 = new double[36];
            for (int i = 0; i < 36; i++) sm3[i] = bins[i] + 0.5 * (bins[(i + 35) % 36] + bins[(i + 1) % 36]);
            var res = new List<double>();
            for (int n = 0; n < count; n++) {
                int best = -1; double bv = 0.0001;
                for (int i = 0; i < 36; i++) {
                    bool far = true;
                    foreach (double hh in res) { double d = Math.Abs(hh - (i * 10 + 5)); d = Math.Min(d, 360 - d); if (d < 35) far = false; }
                    if (far && sm3[i] > bv) { bv = sm3[i]; best = i; }
                }
                if (best < 0) break;
                res.Add(best * 10 + 5);
            }
            return res.ToArray();
        }
    }

    public static Color Hsl(double h, double s, double l) {
        h = ((h % 360) + 360) % 360 / 360.0;
        Func<double, double, double, double> f = (p, q, t) => {
            if (t < 0) t += 1; if (t > 1) t -= 1;
            if (t < 1.0 / 6) return p + (q - p) * 6 * t;
            if (t < 0.5) return q;
            if (t < 2.0 / 3) return p + (q - p) * (2.0 / 3 - t) * 6;
            return p;
        };
        double qq = l < 0.5 ? l * (1 + s) : l + s - l * s, pp = 2 * l - qq;
        return Color.FromArgb((int)Math.Round(f(pp, qq, h + 1.0 / 3) * 255), (int)Math.Round(f(pp, qq, h) * 255), (int)Math.Round(f(pp, qq, h - 1.0 / 3) * 255));
    }

    static double Dist(int a, int b) { int dr = ((a >> 16) & 255) - ((b >> 16) & 255), dg = ((a >> 8) & 255) - ((b >> 8) & 255), db = (a & 255) - (b & 255); return Math.Sqrt(dr * dr + dg * dg + db * db); }
    static double Lum(int c) { return (0.2126 * ((c >> 16) & 255) + 0.7152 * ((c >> 8) & 255) + 0.0722 * (c & 255)) / 255.0; }

    // Máscara do desenho: alpha = forma, cinza = tom (0 escuro .. 255 claro). Recortada e centralizada.
    public static Bitmap Mask(Bitmap src, int outSize, double fill, int forcePlate) {
        int w = src.Width, h = src.Height, opaque = 0; var px = Read(src);
        var buckets = new Dictionary<int, int>(); var sums = new Dictionary<int, long[]>();
        foreach (int c in px) {
            if (((c >> 24) & 255) < 200) continue; opaque++;
            int r = (c >> 16) & 255, g = (c >> 8) & 255, b = c & 255;
            int k = (r / 40) * 100 + (g / 40) * 10 + (b / 40);
            int n; buckets.TryGetValue(k, out n); buckets[k] = n + 1;
            long[] s; if (!sums.TryGetValue(k, out s)) sums[k] = s = new long[3];
            s[0] += r; s[1] += g; s[2] += b;
        }
        int domK = -1, domN = 0;
        foreach (var kv in buckets) if (kv.Value > domN) { domN = kv.Value; domK = kv.Key; }
        double coverage = opaque / (double)(w * h), share = opaque > 0 ? domN / (double)opaque : 0;
        bool plate = forcePlate == 1 || (forcePlate != 0 && ((coverage > 0.40 && share > 0.35) || coverage > 0.55)); // quase todo opaco = tem placa
        int plateC = domK >= 0 ? (int)((sums[domK][0] / domN) << 16 | (sums[domK][1] / domN) << 8 | (sums[domK][2] / domN)) : 0;

        var outPx = new int[w * h]; int minX = w, minY = h, maxX = -1, maxY = -1;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int c = px[y * w + x]; double a = ((c >> 24) & 255) / 255.0;
            if (plate) {
                a *= Math.Max(0, Math.Min(1, (Dist(c, plateC) - 45) / 70.0));
                if (a > 0) {
                    bool nearEdge = false;
                    for (int dy = -6; dy <= 6 && !nearEdge; dy += 2) for (int dx = -6; dx <= 6; dx += 2) {
                        int xx = x + dx, yy = y + dy;
                        if (xx < 0 || yy < 0 || xx >= w || yy >= h || ((px[yy * w + xx] >> 24) & 255) < 200) { nearEdge = true; break; }
                    }
                    if (nearEdge) a = 0;
                }
            }
            if (a < 0.04) continue;
            int tone = plate ? 0 : (int)(Math.Min(1, Lum(c) * 0.75) * 255);
            outPx[y * w + x] = ((int)(a * 255) << 24) | (tone << 16) | (tone << 8) | tone;
            if (x < minX) minX = x; if (y < minY) minY = y; if (x > maxX) maxX = x; if (y > maxY) maxY = y;
        }
        var res = new Bitmap(outSize, outSize, PixelFormat.Format32bppArgb);
        if (maxX < 0) return res;
        using (var glyph = Write(outPx, w, h)) {
            int gw = maxX - minX + 1, gh = maxY - minY + 1;
            double scale = outSize * fill / Math.Max(gw, gh);
            int dw = (int)(gw * scale), dh = (int)(gh * scale);
            using (var g = Graphics.FromImage(res)) {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(glyph, new Rectangle((outSize - dw) / 2, (outSize - dh) / 2, dw, dh), minX, minY, gw, gh, GraphicsUnit.Pixel);
            }
        }
        return res;
    }

    // Pinta a máscara e devolve o PNG em memória (prévia do app)
    public static byte[] ColorizeBytes(string maskPath, Color ink, Color soft) {
        using (var m = new Bitmap(maskPath)) {
            var px = Read(m);
            for (int i = 0; i < px.Length; i++) {
                int a = (px[i] >> 24) & 255; if (a == 0) continue;
                double t = (px[i] & 255) / 255.0;
                int r = (int)(ink.R + (soft.R - ink.R) * t), g = (int)(ink.G + (soft.G - ink.G) * t), b = (int)(ink.B + (soft.B - ink.B) * t);
                px[i] = (a << 24) | (r << 16) | (g << 8) | b;
            }
            using (var o = Write(px, m.Width, m.Height))
            using (var ms = new System.IO.MemoryStream()) { o.Save(ms, ImageFormat.Png); return ms.ToArray(); }
        }
    }

    // Pinta a máscara com a paleta (rápido)
    public static void Colorize(string maskPath, string outPath, Color ink, Color soft) {
        using (var m = new Bitmap(maskPath)) {
            var px = Read(m);
            for (int i = 0; i < px.Length; i++) {
                int a = (px[i] >> 24) & 255; if (a == 0) continue;
                double t = (px[i] & 255) / 255.0;
                int r = (int)(ink.R + (soft.R - ink.R) * t), g = (int)(ink.G + (soft.G - ink.G) * t), b = (int)(ink.B + (soft.B - ink.B) * t);
                px[i] = (a << 24) | (r << 16) | (g << 8) | b;
            }
            using (var o = Write(px, m.Width, m.Height)) o.Save(outPath, ImageFormat.Png);
        }
    }
}