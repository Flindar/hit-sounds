# Synthesises a soundtrack for a "strike" video. No samples, so there is nothing to license.
# .\sound.ps1 -Out sound.wav -Seconds 9 -Raise 4.5 -Hit 5.367 -Fade 6.6 -Typing "0.7,1.9,3.1,4.5,5.4,7.0" [-Video in.mp4 -VideoOut out.mp4]
# Several skills: -Cues "strike,0,0.867,2.1;fire,9.87,10.67,12;flask,18.37,19.17,21.7" (kind,raise,hit,fade) and -Steps "8.4,8.53,..." for footsteps.
# Raise = the staff starts to go up, Hit = the frame where it touches the ground, Fade = the effect starts to disappear.
param([Parameter(Mandatory)][string]$Out, [double]$Seconds = 9, [double]$Raise = 4.5, [double]$Hit = 5.367, [double]$Fade = 6.6,
  [string]$Cues = '', [string]$Steps = '', [string]$Typing = '', [double]$TypeSeconds = 0.6, [string]$Video = '', [string]$VideoOut = '')
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System; using System.IO;
public class HitSound {
  const int SR = 48000; int n; double[] L, R, SL, SR2; Random rnd = new Random(7);   // fixed seed: same sound every time
  double N() { return rnd.NextDouble() * 2 - 1; }
  static double Sm(double a, double b, double x) { x = Math.Max(0, Math.Min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x); }
  void Put(int i, double v, double pan, double send) {
    if (i < 0 || i >= n) return; double a = (pan + 1) * Math.PI / 4, l = v * Math.Cos(a), r = v * Math.Sin(a);
    L[i] += l; R[i] += r; SL[i] += l * send; SR2[i] += r * send; }
  // decaying partials: glass, metal
  void Bell(double t, double f, double amp, double dec, double pan, double send, double[] ratio) {
    int s = (int)(t * SR); double p0 = rnd.NextDouble() * 6;
    for (int i = 0; i < dec * 5 * SR && s + i < n; i++) { double x = i / (double)SR, v = 0;
      for (int k = 0; k < ratio.Length; k++) if (f * ratio[k] < 16000) v += Math.Sin(2 * Math.PI * f * ratio[k] * x + p0 * k) * Math.Exp(-x / dec * (1 + .8 * k)) / (1 + k);
      Put(s + i, v * amp * Math.Min(1, x / .002), pan, send); } }
  // band of noise with a moving centre and its own loudness curve
  void Noise(double a, double b, Func<double, double> freq, Func<double, double> amp, double q, double pan, double send) {
    double lo = 0, bp = 0; for (int i = (int)(a * SR); i < b * SR && i < n; i++) { double u = Math.Max(0, (i / (double)SR - a) / (b - a)), f = 2 * Math.Sin(Math.PI * Math.Min(7000, freq(u)) / SR);
      lo += f * bp; double hi = N() - lo - q * bp; bp += f * hi; Put(i, bp * amp(u), pan, send); } }
  void Creak(double t, double f, double amp, double pan) { double ph = 0; int s = (int)(t * SR), m = (int)(.16 * SR);
    for (int i = 0; i < m; i++) { double u = i / (double)m; ph += f * (1 + .25 * Math.Sin(u * 3) + .02 * N()) / SR; double w = ph - Math.Floor(ph); Put(s + i, (Math.Exp(-w * 9) - .11) * Math.Sin(Math.PI * u) * amp, pan, .4); } }
  double[] Verb(double[] x, int off) { double[] y = new double[n]; int[] c = { 1687, 1931, 2053, 2251, 2467, 2647 };
    foreach (int c0 in c) { int d = c0 + off; double[] b = new double[d]; double lp = 0; for (int i = 0; i < n; i++) { double o = b[i % d]; lp = o * .65 + lp * .35; b[i % d] = x[i] + lp * .86; y[i] += o / 6; } }
    foreach (int a0 in new[] { 347, 113 }) { int d = a0 * 2 + off; double[] b = new double[d]; for (int i = 0; i < n; i++) { double o = b[i % d], v = y[i] + o * .6; b[i % d] = v; y[i] = o - v * .6; } } return y; }
  void Boom(double hit, double amp, double f0) { double ph = 0; for (int i = 0; i < 1.3 * SR; i++) { double x = i / (double)SR; ph += (f0 + 120 * Math.Exp(-x / .045)) / SR; Put((int)(hit * SR) + i, Math.Sin(2 * Math.PI * ph) * amp * Math.Min(1, x / .001) * Math.Exp(-x / .26), 0, .10); } }
  // whirl that speeds up, then flames that crackle until fade
  void Fire(double raise, double hit, double fade) { double len = hit - raise;
    Noise(raise, hit + .25, u => 350 + 1900 * Math.Pow(Math.Sin(Math.PI * u), 2) + 500 * Math.Sin(u * 16), u => .55 * Math.Pow(Math.Sin(Math.PI * Math.Min(1, u)), 1.5), .45, -.2, .3);
    Noise(raise + .1, fade + .3, u => 240 + 60 * Math.Sin(u * 40), u => .30 * Math.Sin(Math.PI * Math.Pow(u, .55)), .8, 0, .3);
    for (int k = 0; k < 60; k++) { double t = raise + .15 + (fade - raise - .1) * rnd.NextDouble(), g = .06 + .16 * rnd.NextDouble(), f = 1500 + 3500 * rnd.NextDouble(); Noise(t, t + .008 + .012 * rnd.NextDouble(), u => f, u => g * (1 - u), .4, N() * .7, .3); }
    Boom(hit, .60, 48); Noise(hit, hit + .5, u => 1500 - 1200 * u, u => .40 * Math.Exp(-u * 5), .6, 0, .5); Bell(hit, 590, .05, .5, -.4, .7, new double[] { 1, 1.51, 2.32, 3.17 }); }
  // throw, breaking glass, deep boom, bubbles for the mushrooms
  void Flask(double raise, double hit, double fade) { double[] gl = { 1, 2.32, 4.25, 6.63 };
    Noise(raise - .12, raise + .22, u => 500 + 1800 * u, u => .45 * Math.Sin(Math.PI * u), .45, .2, .2);
    for (int k = 0; k < 5; k++) { double t = raise + .15 + .13 * k; Noise(t, t + .09, u => 900 + 200 * k, u => .06 * Math.Sin(Math.PI * u), .3, .4, .3); }
    Noise(hit, hit + .10, u => 6000, u => .70 * Math.Exp(-u * 5), .5, .3, .4); Boom(hit + .01, .85, 38); Noise(hit, hit + 1.5, u => 500 - 330 * u, u => .30 * Math.Exp(-u * 3), .7, .2, .5);
    for (int k = 0; k < 22; k++) Bell(hit + .5 * Math.Pow(rnd.NextDouble(), 2), 2400 + 3800 * rnd.NextDouble(), .040, .05 + .10 * rnd.NextDouble(), .3 + N() * .6, .6, gl);
    double[] sc = { 440, 523.25, 587.33, 659.26, 783.99, 880, 1046.5 };
    for (int k = 0; k < 20; k++) { double t = hit + .12 + .035 * k + .05 * rnd.NextDouble(), f = sc[(k * 3) % 7], ph = 0, pan = N() * .8; int m = (int)(.11 * SR); for (int i = 0; i < m; i++) { double u = i / (double)m; ph += f * (.55 + .75 * u) / SR; Put((int)(t * SR) + i, Math.Sin(2 * Math.PI * ph) * .15 * Math.Sin(Math.PI * Math.Sqrt(u)), pan, .5); } }
    for (int k = 0; k < 7; k++) Bell(fade + .06 * k, sc[6 - k], .030, .20, .7 - 1.4 * k / 6.0, 1, new double[] { 1, 2.76 }); }
  static readonly double[] Steel = { 1, 1.83, 2.71, 3.96, 5.23 };
  static readonly double[] Insen = { 440, 466.16, 587.33, 659.26, 783.99, 880, 932.33, 1174.66, 1318.5, 1568 };   // Japanese in-sen scale
  // one wide cut: cloth, blade through the air, ringing steel, petals
  void Slash(double raise, double hit, double fade) {
    Noise(Math.Max(0, raise - .15), raise + .15, u => 420 + 200 * u, u => .14 * Math.Sin(Math.PI * u), .6, -.2, .2);
    Noise(hit - .17, hit + .16, u => 900 + 5200 * Math.Sin(Math.PI * Math.Min(1, u * .9)), u => .95 * Math.Pow(Math.Sin(Math.PI * u), 2.2), .35, .1, .3);
    Bell(hit, 1870, .11, .42, .2, .7, Steel); Bell(hit + .004, 2790, .06, .30, -.2, .7, Steel); Boom(hit, .55, 44); Noise(hit, hit + .6, u => 700 - 400 * u, u => .22 * Math.Exp(-u * 4), .7, 0, .5);
    for (int k = 0; k < 14; k++) Bell(hit + .08 + .06 * k + .03 * rnd.NextDouble(), Insen[(k * 3) % 10] * 2, .030, .22, N() * .8, .9, new double[] { 1, 2.76 }); }
  // dash, six thin cuts, silence, then all of them open at once
  void Cuts(double raise, double hit, double fade) {
    Noise(raise - .32, raise + .05, u => 400 + 3200 * u, u => .60 * u * u * (u > .9 ? (1 - u) * 10 : 1), .4, -.6, .3);
    for (int k = 0; k < 6; k++) { double t = raise + .12 * k; Noise(t, t + .07, u => 3200 + 3600 * u, u => .42 * Math.Sin(Math.PI * u), .3, -.7 + .28 * k, .3); Bell(t + .02, 2100 + 260 * k, .060, .16, -.7 + .28 * k, .7, Steel); }
    Noise(hit - .95, hit - .45, u => 2400 - 1900 * u, u => .40 * Math.Sin(Math.PI * u), .45, .5, .3);
    Bell(hit - .12, 3100, .07, .05, .3, .5, Steel); Boom(hit, .85, 40); Noise(hit, hit + .12, u => 5200, u => .60 * Math.Exp(-u * 5), .5, 0, .4); Noise(hit, hit + 1.3, u => 600 - 420 * u, u => .30 * Math.Exp(-u * 3.5), .7, 0, .5);
    for (int k = 0; k < 6; k++) Bell(hit + .012 * k, 1600 + 330 * k, .055, .38, -.8 + .32 * k, .8, Steel);
    for (int k = 0; k < 18; k++) Bell(hit + .1 + 1.1 * rnd.NextDouble(), Insen[k % 10] * 2, .024, .20, N() * .8, .9, new double[] { 1, 2.76 }); }
  // jump, falling air, ground hit with stones, notes climbing with the petals
  void Leap(double raise, double hit, double fade) {
    Noise(raise, raise + .55, u => 350 + 1500 * u, u => .42 * Math.Sin(Math.PI * u), .5, -.2, .3); Noise(hit - .34, hit, u => 700 + 3800 * u * u, u => .85 * u * u * u, .4, 0, .2);
    Boom(hit, 1.0, 36); Bell(hit, 190, .30, .05, 0, .5, Steel); Noise(hit, hit + .2, u => 2200 - 1600 * u, u => .80 * Math.Exp(-u * 5), .7, .1, .6); Noise(hit, hit + 1.6, u => 240 - 160 * u, u => .34 * Math.Exp(-u * 3), .7, 0, .4); Bell(hit + .01, 1420, .08, .6, .2, .7, Steel);
    for (int k = 0; k < 16; k++) { double t = hit + .12 + .7 * rnd.NextDouble(), g = 1400 + 1800 * rnd.NextDouble(); Noise(t, t + .012, u => g, u => .20 * (1 - u), .4, N() * .7, .4); }
    int n0 = 26; for (int k = 0; k < n0; k++) { double u = k / (double)n0; Bell(hit + .25 + (fade - hit - .3) * Math.Pow(u, .85), Insen[k % 10] * (k < 10 ? 1 : k < 20 ? 2 : 3), .050 * (1 - .55 * u), .30, Math.Sin(k * .9) * .8, .9, new double[] { 1, 2, 2.76 }); }
    Noise(hit + .1, fade, u => 900 + 1700 * u, u => .10 * Math.Sin(Math.PI * u), .5, 0, .5); }
  static readonly double[] Wood = { 1, 1.58, 2.24, 2.92 };
  static readonly double[] Ice = { 880, 1046.5, 1174.7, 1318.5, 1568, 1760, 2093 };
  // shield hit: wooden thud, iron boss, splinters of ice, then a turn with the axe
  void Bash(double raise, double hit, double fade) {
    Noise(raise, hit, u => 260 + 900 * u * u, u => .50 * u * u, .5, .3, .2);
    Boom(hit, .95, 46); Bell(hit, 128, .42, .07, .1, .5, Wood); Bell(hit + .003, 196, .26, .05, -.1, .5, Wood); Noise(hit, hit + .14, u => 1900 - 1300 * u, u => .75 * Math.Exp(-u * 6), .7, .1, .5); Bell(hit + .006, 930, .10, .50, .2, .7, Steel);
    Noise(hit, hit + .9, u => 900 + 2600 * u, u => .14 * Math.Sin(Math.PI * Math.Sqrt(u)), .4, 0, .6);
    for (int k = 0; k < 12; k++) Bell(hit + .04 + .03 * k * rnd.NextDouble(), Ice[(k * 3) % 7] * 2, .030, .14, N() * .8, .8, new double[] { 1, 2.76 });
    Noise(fade - .70, fade + .05, u => 500 + 2300 * Math.Pow(Math.Sin(Math.PI * u), 2), u => .85 * Math.Pow(Math.Sin(Math.PI * u), 1.6), .4, -.4, .3); Bell(fade - .30, 1650, .04, .40, .4, .8, Steel); }
  // raise = the bolt reaches the axe, hit = the axe reaches the ground
  void Storm(double raise, double hit, double fade) {
    Noise(raise - .55, raise, u => 300 + 500 * u, u => .18 * u * u, .6, 0, .4);
    Noise(raise, raise + .06, u => 6500, u => .95 * (1 - u), .4, -.2, .5); for (int k = 0; k < 26; k++) { double t = raise + .42 * rnd.NextDouble(), g = 2500 + 4200 * rnd.NextDouble(); Noise(t, t + .010 + .014 * rnd.NextDouble(), u => g, u => .45 * (1 - u), .35, N() * .7, .4); }
    Boom(raise + .02, .55, 52); Noise(raise + .03, raise + .9, u => 200 - 90 * u, u => .45 * Math.Exp(-u * 2.2), .8, .1, .5);
    Noise(hit - .26, hit, u => 600 + 3000 * u * u, u => .80 * u * u * u, .4, 0, .2);
    Boom(hit, 1.0, 34); Bell(hit, 190, .30, .05, 0, .5, Steel); Noise(hit, hit + .2, u => 2400 - 1700 * u, u => .85 * Math.Exp(-u * 5), .7, .1, .6); Noise(hit, hit + 1.5, u => 210 - 130 * u, u => .50 * Math.Exp(-u * 2.6) * (.7 + .3 * Math.Sin(u * 37)), .8, 0, .5);
    for (int k = 0; k < 22; k++) { double t = hit + .75 * Math.Pow(rnd.NextDouble(), 1.4), g = 2200 + 3800 * rnd.NextDouble(); Noise(t, t + .012, u => g, u => .26 * (1 - u), .35, N() * .8, .5); }
    for (int k = 0; k < 9; k++) Bell(hit + .10 + .09 * k, Ice[6 - k % 7], .034, .30, .7 - 1.4 * k / 8.0, .9, new double[] { 1, 2.76, 5.4 }); }
  void Strike(double raise, double hit, double fade) { double[] glass = { 1, 2.76, 5.4 }, metal = { 1, 1.51, 2.32, 3.17, 4.61 };
    // raise, then the fall
    Noise(raise, hit - .28, u => 280 + 700 * u, u => .16 * u * u, .5, -.3, .3);
    Noise(hit - .26, hit, u => 500 + 2600 * u * u, u => .75 * u * u * u, .45, -.35, .15);
    // hit: deep drop, wood knock, crack, lantern ring
    double ph = 0; for (int i = 0; i < 1.3 * SR; i++) { double x = i / (double)SR; ph += (42 + 120 * Math.Exp(-x / .045)) / SR; Put((int)(hit * SR) + i, Math.Sin(2 * Math.PI * ph) * .85 * Math.Min(1, x / .001) * Math.Exp(-x / .26), 0, .10); }
    Bell(hit, 215, .34, .045, -.3, .5, metal); Noise(hit, hit + .16, u => 2400 - 1700 * u, u => .75 * Math.Exp(-u * 6), .7, -.2, .6);
    Noise(hit, hit + 1.4, u => 260 - 170 * u, u => .30 * Math.Exp(-u * 4), .7, 0, .4); Bell(hit + .01, 740, .075, .55, -.45, .7, metal);
    // light wave, sparks, crystals growing one after another (A minor pentatonic)
    Noise(hit + .02, hit + .95, u => 700 + 3600 * u, u => .11 * Math.Sin(Math.PI * Math.Sqrt(u)), .4, .2, .6);
    double[] sc = { 880, 1046.5, 1174.7, 1318.5, 1568, 1760, 2093, 2349.3, 2637 };
    for (int k = 0; k < 13; k++) Bell(hit + .05 + .017 * k + .02 * rnd.NextDouble(), sc[(k * 4) % 9], .055, .30 + .25 * rnd.NextDouble(), -.8 + 1.6 * k / 12.0, .9, glass);
    for (int k = 0; k < 16; k++) Bell(hit + .15 + 1.0 * rnd.NextDouble(), 3000 + 2600 * rnd.NextDouble(), .012, .06, N() * .8, .8, glass);
    // crystals disappear: the same notes going down
    for (int k = 0; k < 8; k++) Bell(fade + .055 * k, sc[8 - k] * .5, .026, .22, .7 - 1.4 * k / 7.0, 1, glass);
  }
  public static void Make(string path, double sec, double raise, double hit, double fade, double[] typing, double typeSec, string[] kinds, double[] cue, double[] steps) { new HitSound().Run(path, sec, raise, hit, fade, typing, typeSec, kinds, cue, steps); }
  void Run(string path, double sec, double raise, double hit, double fade, double[] typing, double typeSec, string[] kinds, double[] cue, double[] steps) {
    n = (int)Math.Round(sec * SR); L = new double[n]; R = new double[n]; SL = new double[n]; SR2 = new double[n];
    // night air and a low chord, pulled down just before the hit so that the hit feels bigger
    foreach (double pan in new[] { -.8, .8 }) Noise(0, sec, u => 330 + 130 * Math.Sin(u * 9 + pan), u => .030 + .012 * Math.Sin(u * 14 + pan * 2), .9, pan, .2);
    double[] ch = { 55, 110, 164.81, 220, 261.63 };
    for (int i = 0; i < n; i++) { double t = i / (double)SR, duck = 1, v = 0, w = 0; for (int q = 0; q < cue.Length; q += 3) duck *= 1 - .75 * Sm(Math.Min(cue[q] + .3, cue[q + 1] - .3), cue[q + 1] - .03, t) * (1 - Sm(cue[q + 1] + .1, cue[q + 1] + 1.6, t));
      for (int k = 0; k < 5; k++) { double a = (.8 + .2 * Math.Sin(t * (.5 + .13 * k) + k)) / (1.4 + k * .5); v += a * Math.Sin(2 * Math.PI * ch[k] * t); w += a * Math.Sin(2 * Math.PI * ch[k] * 1.003 * t + 1); }
      L[i] += v * .045 * duck; R[i] += w * .045 * duck; SL[i] += v * .012 * duck; SR2[i] += w * .012 * duck; }
    for (int k = 0; k < sec * 7; k++) { double t = rnd.NextDouble() * (sec - .1); Noise(t, t + .012, u => 2600, u => .05 * (1 - u), .5, -.4, .2); }
    // console typing
    foreach (double t0 in typing) for (double t = t0; t < t0 + typeSec; t += .055 + .035 * rnd.NextDouble()) { double g = .16 + .08 * rnd.NextDouble(), f = 2200 + 1400 * rnd.NextDouble(); Noise(t, t + .014, u => f, u => g * Math.Exp(-u * 5), .35, .15, .05); }
    // quiet music box between the skills, only when there is more than one cue
    bool koto = Array.IndexOf(kinds, "slash") >= 0;
    if (kinds.Length > 1) { double[] ar = { 220, 329.63, 440, 523.25, 493.88, 440, 329.63, 261.63, 174.61, 261.63, 349.23, 440, 392, 329.63, 293.66, 246.94 };
      if (koto) ar = new double[] { 220, 0, 329.63, 349.23, 440, 0, 466.16, 440, 293.66, 0, 329.63, 233.08, 220, 0, 164.81, 0 };
      for (int k = 0; k * .25 < sec - .5; k++) { double t = k * .25, g = 1; for (int q = 0; q < cue.Length; q += 3) if (t > cue[q] - .1 && t < cue[q + 1] + .9) g = 0; if (g > 0 && ar[k % 16] > 0) Bell(t, ar[k % 16] * (k % 32 < 16 ? 1 : 2), .085, .28, (k % 4 - 1.5) * .3, .7, new double[] { 1, 2, 3.01 }); } }
    foreach (double t in steps) { Noise(t, t + .07, u => 420 - 260 * u, u => .95 * Math.Exp(-u * 5), .6, .1, .25); Noise(t, t + .03, u => 2400, u => .05 * (1 - u), .6, .1, .2); }
    for (int q = 0; q < kinds.Length; q++) { double a = cue[q * 3], b = cue[q * 3 + 1], z = cue[q * 3 + 2]; if (kinds[q] == "fire") Fire(a, b, z); else if (kinds[q] == "flask") Flask(a, b, z); else if (kinds[q] == "slash") Slash(a, b, z); else if (kinds[q] == "cuts") Cuts(a, b, z); else if (kinds[q] == "leap") Leap(a, b, z); else if (kinds[q] == "bash") Bash(a, b, z); else if (kinds[q] == "storm") Storm(a, b, z); else Strike(a, b, z); }
    double[] vl = Verb(SL, 0), vr = Verb(SR2, 23); double pk = 0;
    for (int i = 0; i < n; i++) { double t = i / (double)SR, e = Sm(0, .12, t) * (1 - Sm(sec - .35, sec - .01, t)); L[i] = Math.Tanh((L[i] + vl[i] * .8) * 1.5) * e; R[i] = Math.Tanh((R[i] + vr[i] * .8) * 1.5) * e; pk = Math.Max(pk, Math.Max(Math.Abs(L[i]), Math.Abs(R[i]))); }
    if (!(pk > .01)) throw new Exception("The soundtrack is silent or broken");
    double g2 = .69 / pk;   // sample peak -3.2 dB, leaves room for peaks between samples
    using (BinaryWriter w = new BinaryWriter(File.Create(path))) { w.Write(0x46464952); w.Write(36 + n * 4); w.Write(0x45564157); w.Write(0x20746D66); w.Write(16); w.Write((short)1); w.Write((short)2); w.Write(SR); w.Write(SR * 4); w.Write((short)4); w.Write((short)16); w.Write(0x61746164); w.Write(n * 4);
      for (int i = 0; i < n; i++) { w.Write((short)(L[i] * g2 * 32767)); w.Write((short)(R[i] * g2 * 32767)); } }
  }
}
'@
$inv = [Globalization.CultureInfo]::InvariantCulture
$times = [double[]]@($Typing -split ',' | Where-Object { $_.Trim() } | ForEach-Object { [double]::Parse($_.Trim(), $inv) })
if (-not $Cues) { $Cues = [string]::Format($inv, 'strike,{0},{1},{2}', $Raise, $Hit, $Fade) }
$kinds = [string[]]@($Cues -split ';' | ForEach-Object { $_.Split(',')[0].Trim() }); $cue = [double[]]@($Cues -split ';' | ForEach-Object { $_.Split(',')[1..3] } | ForEach-Object { [double]::Parse($_.Trim(), $inv) })
$st = [double[]]@($Steps -split ',' | Where-Object { $_.Trim() } | ForEach-Object { [double]::Parse($_.Trim(), $inv) })
$Out = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out)
[HitSound]::Make($Out, $Seconds, $Raise, $Hit, $Fade, $times, $TypeSeconds, $kinds, $cue, $st)
if ($Video) {
  if (-not $VideoOut) { throw 'Give -VideoOut together with -Video' }
  & ffmpeg -v error -y -i $Video -i $Out -map 0:v -map 1:a -c:v copy -c:a aac -b:a 192k -movflags +faststart $VideoOut
  if ($LASTEXITCODE) { throw 'ffmpeg failed' }
}
"OK $Out"
