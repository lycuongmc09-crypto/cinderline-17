
import argparse, math, subprocess, sys, time, wave
from pathlib import Path
import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
VOICE_IN = ROOT / ".work-until" / "raw-voice"
VOICE_OUT = ROOT / "assets" / "audio" / "voice"
MUSIC_OUT = ROOT / "assets" / "audio" / "music"
AMB_OUT = ROOT / "assets" / "audio" / "amb"
RAW_TMP = ROOT / ".work-until" / "raw-music"
for d in (VOICE_OUT, MUSIC_OUT, AMB_OUT, RAW_TMP):
    d.mkdir(parents=True, exist_ok=True)

def mf(midi):
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))

def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)

def fft_filter(x, hp=None, lp=None, hp_order=2):
    # x: (n,) or (n,2). Smooth 2nd-order style magnitude response.
    n = x.shape[0]
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    gain = np.ones_like(f)
    if hp:
        r = f / float(hp)
        gain *= (r ** (2*hp_order)) / (1.0 + r ** (2*hp_order) + 1e-12)
        gain = np.sqrt(gain) if False else gain
        # the above at f=hp gives 0.5; fine
    if lp:
        r = f / float(lp)
        gain *= 1.0 / (1.0 + r ** 4)
    if x.ndim == 2:
        X = X * gain[:, None]
    else:
        X = X * gain
    return np.fft.irfft(X, n=n, axis=0)

def write_wav(path, data):
    data = np.clip(data, -1.0, 1.0)
    ints = (data * 32767).astype(np.int16)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(ints.shape[1] if ints.ndim == 2 else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(ints.tobytes())

def read_wav_mono(path):
    with wave.open(str(path), "rb") as w:
        ch = w.getnchannels(); sw = w.getsampwidth(); fr = w.getframerate(); n = w.getnframes()
        raw = w.readframes(n)
    if sw == 2:
        x = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0
    else:
        x = np.frombuffer(raw, dtype=np.uint8).astype(np.float64) / 128.0 - 1.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    if fr != SR:
        t_old = np.arange(len(x)) / fr
        t_new = np.arange(int(round(len(x) * SR / fr))) / SR
        x = np.interp(t_new, t_old, x)
    return x

def encode_ogg(wav_path, ogg_path, mono=False):
    cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(wav_path), "-ac", "1" if mono else "2",
           "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "5", str(ogg_path)]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("ffmpeg failed for %s: %s" % (ogg_path, r.stderr[-2000:]))
    return ogg_path.stat().st_size

def trim_silence(x, thresh=0.015, pad_ms=80):
    if len(x) == 0:
        return x
    # frame RMS 10ms
    frame = 441
    n = len(x) // frame
    if n == 0:
        return x
    rms = np.sqrt(np.mean(x[:n*frame].reshape(n, frame) ** 2, axis=1) + 1e-12)
    idx = np.where(rms > thresh)[0]
    if len(idx) == 0:
        return x
    pad = int(pad_ms * SR / 1000)
    start = max(0, idx[0] * frame - pad)
    end = min(len(x), (idx[-1] + 1) * frame + pad)
    return x[start:end]

def fade_edges(x, fade_in_ms=30, fade_out_ms=120):
    y = x.copy()
    ni = int(fade_in_ms * SR / 1000); no = int(fade_out_ms * SR / 1000)
    if ni > 0 and len(y) > ni:
        y[:ni] *= 0.5 - 0.5 * np.cos(np.linspace(0, math.pi, ni))
    if no > 0 and len(y) > no:
        y[-no:] *= 0.5 + 0.5 * np.cos(np.linspace(0, math.pi, no))
    return y

# ---------------- VOICE ----------------
WARDEN_IDS = {"warden_taunt", "warden_phase", "warden_death"}

def process_voice_file(wav_path):
    vid = wav_path.stem
    is_warden = vid in WARDEN_IDS
    x = read_wav_mono(wav_path)
    x = trim_silence(x)
    rng = np.random.default_rng(abs(hash(vid)) % 100000)
    if is_warden:
        # pitch down ~7% by resampling + lengthen (SSML already -10%)
        new_len = int(len(x) / 0.94)
        x = np.interp(np.linspace(0, len(x)-1, new_len), np.arange(len(x)), x)
        x = np.tanh(x * 2.6) * 0.7
        x = fft_filter(x, hp=250, lp=2200)
        # gentle bitcrush
        x = np.round(x * 512) / 512.0
    else:
        x = fft_filter(x, hp=320, lp=3200)
        x = np.tanh(x * 1.6) / 1.6 * 1.15
        x = np.round(x * 1024) / 1024.0
    # static bed + crackle
    noise = rng.standard_normal(len(x))
    noise = fft_filter(noise, hp=320, lp=3200)
    noise /= (np.max(np.abs(noise)) + 1e-9)
    bed_amp = 0.020 if is_warden else 0.012
    x = x + noise * bed_amp * (0.8 + 0.2 * np.sin(np.arange(len(x)) / SR * 0.7))
    # crackle impulses
    for _ in range(int(len(x) / SR * 3)):
        pos = int(rng.integers(0, max(1, len(x)-2000)))
        ln = int(rng.integers(20, 300))
        burst = rng.standard_normal(ln) * np.exp(-np.arange(ln) / 40.0) * rng.uniform(0.02, 0.09)
        x[pos:pos+ln] += burst
    x = fade_edges(x, 25, 110)
    peak = np.max(np.abs(x))
    if peak > 1e-6:
        x = x * (0.9 / peak)
    rms = float(np.sqrt(np.mean(x ** 2) + 1e-12))
    if rms > 0.30:
        x *= 0.30 / rms
    tmp = RAW_TMP / (vid + "_voice.wav")
    write_wav(tmp, x[:, None] if x.ndim == 1 else x)
    out = VOICE_OUT / (vid + ".ogg")
    size = encode_ogg(tmp, out, mono=True)
    dur = len(x) / SR
    print("voice %-16s dur=%.2fs peak=%.2f rms=%.3f size=%d" % (vid, dur, float(np.max(np.abs(x))), rms, size), flush=True)
    return dur

def do_voice():
    files = sorted(VOICE_IN.glob("*.wav"))
    if not files:
        print("No raw voice wavs in", VOICE_IN); return
    bad = []
    for f in files:
        d = process_voice_file(f)
        if d <= 0.8:
            bad.append((f.name, d))
    print("VOICE_DONE count=%d bad=%s" % (len(files), bad))

# ---------------- MUSIC SYNTH HELPERS ----------------
def pan_gains(pan):
    # pan -1..1
    l = math.cos((pan + 1) * math.pi / 4)
    r = math.sin((pan + 1) * math.pi / 4)
    return l, r

def add_to(buf, start_s, sig, pan=0.0):
    s = int(start_s * SR)
    if s >= len(buf):
        return
    if sig.ndim == 1:
        l, r = pan_gains(pan)
        e = min(len(buf), s + len(sig)); ln = e - s
        if ln <= 0: return
        buf[s:e, 0] += sig[:ln] * l
        buf[s:e, 1] += sig[:ln] * r
    else:
        e = min(len(buf), s + len(sig)); ln = e - s
        if ln <= 0: return
        buf[s:e] += sig[:ln]

def seg_env(n, attack_s=0.5, release_s=0.5, sustain=1.0):
    env = np.ones(n)
    a = min(int(attack_s * SR), n); r = min(int(release_s * SR), n)
    if a > 0: env[:a] *= smoothstep(np.arange(a) / a)
    if r > 0: env[-r:] *= 1.0 - smoothstep(np.arange(r) / r)
    return env * sustain

def pad_layer(start_s, dur_s, midi_notes, amp=0.12, cutoff=1800, attack=1.8, release=1.8, seed=0, buf_len=None):
    n = int(dur_s * SR)
    if buf_len is not None:
        s = int(start_s * SR); n = min(n, buf_len - s)
        if n <= 0: return np.zeros((0,2))
    t = np.arange(n) / SR
    env = seg_env(n, attack, release)
    # gentle internal LFO
    env = env * (0.92 + 0.08 * np.sin(2*np.pi*0.08*t + seed))
    sig = np.zeros((n, 2))
    detunes = [-14, -7, 0, 7, 14]
    rng = np.random.default_rng(seed)
    for ni, m in enumerate(midi_notes):
        base_pan = -0.5 + (0.5 if len(midi_notes)>1 else 0) + (ni - (len(midi_notes)-1)/2) * 0.22
        for vi, cents in enumerate(detunes):
            f = mf(m) * (2 ** (cents/1200.0))
            pan = np.clip(base_pan + (vi-2)*0.10, -0.9, 0.9)
            phase = (f * t + rng.uniform(0,1)) % 1.0
            saw = 2*phase - 1
            # soften saw a bit: blend with sine fundamental
            tone = 0.75*saw + 0.45*np.sin(2*np.pi*f*t + vi)
            l, r = pan_gains(float(pan))
            sig[:,0] += tone * l; sig[:,1] += tone * r
    sig *= env[:,None] * (amp / max(1, len(midi_notes)))
    sig = fft_filter(sig, hp=70, lp=cutoff)
    return sig

def bass_tone(dur_s, freq, amp=0.3, saw_mix=0.25):
    n = int(dur_s*SR); t = np.arange(n)/SR
    env = seg_env(n, 0.02, 0.08)
    phase = (freq*t) % 1.0
    sig = np.sin(2*np.pi*freq*t) + saw_mix*(2*phase-1) + 0.3*np.sin(2*np.pi*freq*2*t)
    return sig * env * amp

def bell_tone(dur_s, freq, amp=0.2, inharmonic=False, decay=4.0):
    n = int(dur_s*SR); t = np.arange(n)/SR
    env = np.exp(-t*decay) * smoothstep(t/0.005)
    # long tail fade last 10%
    tail = int(n*0.1)
    if tail>0: env[-tail:] *= 1-smoothstep(np.arange(tail)/tail)
    if inharmonic:
        partials = [(1,1.0),(2.76,0.55),(5.40,0.30),(8.93,0.15)]
    else:
        partials = [(1,1.0),(2,0.45),(3,0.18),(4.2,0.10)]
    sig = np.zeros(n)
    for mult, a in partials:
        sig += a*np.sin(2*np.pi*freq*mult*t)
    return sig*env*amp

def pluck_tone(dur_s, freq, amp=0.18):
    n = int(dur_s*SR); t = np.arange(n)/SR
    env = np.exp(-t*3.2) * smoothstep(t/0.004)
    tail=int(n*0.15)
    if tail>0: env[-tail:] *= 1-smoothstep(np.arange(tail)/tail)
    sig = np.sin(2*np.pi*freq*t) + 0.5*np.sin(2*np.pi*freq*2*t) + 0.22*np.sin(2*np.pi*freq*3*t) + 0.08*np.sin(2*np.pi*freq*4*t)
    return sig*env*amp

def kick_tone(amp=0.7):
    dur=0.32; n=int(dur*SR); t=np.arange(n)/SR
    f = 48 + 110*np.exp(-t*28)
    phase = np.cumsum(f)/SR
    env = np.exp(-t*11)*smoothstep(t/0.002)
    return np.sin(2*np.pi*phase)*env*amp

def snare_tone(rng, amp=0.35):
    dur=0.22; n=int(dur*SR); t=np.arange(n)/SR
    noise = rng.standard_normal(n)
    noise = fft_filter(noise, hp=1200, lp=7000)
    env = np.exp(-t*16)*smoothstep(t/0.002)
    tone = np.sin(2*np.pi*185*t)*np.exp(-t*22)
    return (noise*0.8 + tone*0.5)*env*amp

def hat_tone(rng, amp=0.10, dur=0.06):
    n=int(dur*SR); t=np.arange(n)/SR
    noise = rng.standard_normal(n)
    noise = fft_filter(noise, hp=6000, lp=16000)
    env = np.exp(-t*70)
    return noise*env*amp

def metal_hit(rng, amp=0.18, base=900):
    dur=0.5; n=int(dur*SR); t=np.arange(n)/SR
    env = np.exp(-t*7)*smoothstep(t/0.002)
    sig=np.zeros(n)
    for mult in [1,1.48,2.09,2.94,4.2]:
        sig += np.sin(2*np.pi*base*mult*rng.uniform(0.97,1.03)*t) / mult
    return sig*env*amp

def noise_segment(dur_s, amp, hp, lp, rng, lfo_rate=0.0, lfo_depth=0.0):
    n=int(dur_s*SR); t=np.arange(n)/SR
    sig = np.column_stack([rng.standard_normal(n), rng.standard_normal(n)])
    sig = fft_filter(sig, hp=hp, lp=lp)
    peak = np.max(np.abs(sig))+1e-9
    sig = sig/peak*amp
    env = seg_env(n, 0.4, 0.4)
    if lfo_depth>0:
        env = env*(1-lfo_depth + lfo_depth*(0.5+0.5*np.sin(2*np.pi*lfo_rate*t)))
    return sig*env[:,None]

def add_reverb(mix, wet_rms_ratio=0.35, ir_dur=2.2, seed=1):
    rng = np.random.default_rng(seed)
    n=len(mix); ir_n=int(ir_dur*SR)
    t=np.arange(ir_n)/SR
    ir = rng.standard_normal((ir_n,2)) * np.exp(-t/0.55)[:,None]
    ir = fft_filter(ir, hp=250, lp=6500)
    # normalize IR RMS-ish
    ir /= (np.sqrt(np.mean(ir**2))+1e-9)
    size = 1
    while size < n+ir_n: size*=2
    wet=np.zeros_like(mix)
    for ch in range(2):
        X=np.fft.rfft(mix[:,ch], size); H=np.fft.rfft(ir[:,ch], size)
        wet[:,ch]=np.fft.irfft(X*H, size)[:n]
    dry_rms=np.sqrt(np.mean(mix**2)+1e-12); wet_rms=np.sqrt(np.mean(wet**2)+1e-12)
    wet *= (dry_rms*wet_rms_ratio)/wet_rms
    return mix+wet

def seamless(x, target_s, fade_s=3.0):
    total=int(target_s*SR); fade=int(fade_s*SR)
    out=np.zeros((total, x.shape[1]) if x.ndim==2 else (total,))
    # x should be target+fade long; if longer/shorter adjust
    src_len=len(x)
    base_len=min(total, src_len)
    out[:base_len]=x[:base_len]
    # blend region: out[i]=(1-w)*x[total+i]+w*x[i]  (requires x up to total+fade)
    if src_len >= total+fade and fade>0:
        w=np.linspace(0,1,fade)[:,None] if x.ndim==2 else np.linspace(0,1,fade)
        seg = x[total:total+fade]
        orig = x[:fade]
        blended = (1-w)*seg + w*orig
        out[:fade]=blended
        out[fade:total]=x[fade:total]
    else:
        # short click-avoid fades
        out = out * seg_env(total, 0.02, 0.02)[:,None] if x.ndim==2 else out*seg_env(total,0.02,0.02)
    return out

def finish_track(buf_gen, target_s, fade_s, peak_target, seed, reverb_wet=0.35, saturate=0.0):
    x = seamless(buf_gen, target_s, fade_s)
    if reverb_wet>0:
        x = add_reverb(x, wet_rms_ratio=reverb_wet, seed=seed)
    if saturate>0:
        x = np.tanh(x*(1.0+saturate))/(1.0+0.3*saturate)
    peak=np.max(np.abs(x))+1e-12
    x = x*(peak_target/peak)
    return x

def save_track(name, x, out_dir, peak_target):
    tmp = RAW_TMP/(name+"_tmp.wav")
    write_wav(tmp, x)
    out = out_dir/(name+".ogg")
    size = encode_ogg(tmp, out, mono=False)
    dur=len(x)/SR; pk=float(np.max(np.abs(x))); rms=float(np.sqrt(np.mean(x**2)+1e-12))
    print("track %-12s dur=%.2fs peak=%.3f rms=%.3f size=%d" % (name, dur, pk, rms, size), flush=True)
    return dur, pk, rms

def chord_seq(buf, progression, chord_dur, amp, cutoff, attack=1.8, seed0=0, pad_buf=None):
    target = pad_buf if pad_buf is not None else buf
    tpos=0.0
    for i,(root, notes) in enumerate(progression):
        seg = pad_layer(tpos, chord_dur+0.6, notes, amp=amp, cutoff=cutoff, attack=attack, release=1.8, seed=seed0+i*7, buf_len=len(target))
        add_to(target, tpos, seg, pan=0.0)
        tpos += chord_dur
        if int(tpos*SR) >= len(target): break
    return target

# ---------------- MUSIC TRACKS ----------------
def make_title():
    target=64; gen=target+3; fade=3.0
    buf=np.zeros((int(gen*SR),2))
    prog=[(38,[50,53,57,62]),(34,[46,50,53,58]),(41,[53,57,60,65]),(36,[48,52,55,60]),(38,[50,53,57,62]),(43,[55,58,62,65]),(45,[52,57,61,64]),(38,[50,53,57,62]),(38,[50,53,57,62])]
    chord_seq(buf, prog, 8.0, amp=0.55, cutoff=1700, seed0=10)
    rng=np.random.default_rng(42)
    for ci,(root,notes) in enumerate(prog):
        start=ci*8.0
        # sub drone
        n=int(8*SR); t=np.arange(n)/SR
        s=np.sin(2*np.pi*mf(root)*t)*0.16 + np.sin(2*np.pi*mf(root+7)*t)*0.05
        add_to(buf, start, s*seg_env(n,1.2,1.2), pan=0)
        # bells sparse
        for _ in range(rng.integers(2,4)):
            bt=start+rng.uniform(0.8,7.0)
            note=int(rng.choice(notes))+12
            add_to(buf, bt, bell_tone(2.8, mf(note), amp=0.12), pan=float(rng.uniform(-0.6,0.6)))
    # distant rumble
    add_to(buf, 0, noise_segment(gen, 0.06, 30, 160, rng, lfo_rate=0.05, lfo_depth=0.6), pan=0)
    return finish_track(buf, target, fade, 0.85, seed=11, reverb_wet=0.45)

def make_zone1():
    target=72; gen=target+3
    buf=np.zeros((int(gen*SR),2))
    prog=[(38,[50,53,57,62]),(34,[46,50,53,58]),(41,[53,57,60,65]),(33,[45,49,52,57]),(38,[50,53,57,62]),(43,[55,58,62,65]),(36,[48,52,55,60]),(45,[49,52,57,61]),(38,[50,53,57,62]),(38,[50,53,57,62])]
    chord_seq(buf, prog, 7.5, amp=0.48, cutoff=1500, seed0=20)
    rng=np.random.default_rng(43)
    beat=60/70
    for ci,(root,notes) in enumerate(prog):
        start=ci*7.5
        # low pulse each beat
        tt=start
        while tt < start+7.5:
            add_to(buf, tt, bass_tone(0.5, mf(root), amp=0.22), pan=0)
            tt+=beat
        for _ in range(3):
            bt=start+rng.uniform(0.5,6.8)
            note=int(rng.choice(notes))+12
            add_to(buf, bt, pluck_tone(1.8, mf(note), amp=0.10), pan=float(rng.uniform(-0.7,0.7)))
    add_to(buf, 0, noise_segment(gen, 0.025, 2500, 9500, rng, lfo_rate=0.07, lfo_depth=0.4), pan=0)
    return finish_track(buf, target, 3.0, 0.85, seed=21, reverb_wet=0.45)

def make_zone2():
    target=72; gen=target+3
    buf=np.zeros((int(gen*SR),2))
    prog=[(33,[45,52,57,60]),(34,[46,53,58,62]),(33,[45,52,57,60]),(33,[45,52,57,63]),(29,[41,48,53,57]),(28,[44,52,56,59]),(33,[45,52,57,60]),(34,[46,53,58,62]),(33,[45,52,57,60])]
    chord_seq(buf, prog, 8.0, amp=0.42, cutoff=1300, seed0=30)
    rng=np.random.default_rng(44)
    # hollow drone A1/E2 continuous
    n=len(buf); t=np.arange(n)/SR
    drone=((np.sin(2*np.pi*mf(33)*t)*0.18+np.sin(2*np.pi*mf(40)*t)*0.07)*seg_env(n,2,2))[:,None]
    buf += drone * np.array([1,1])
    # heartbeat double thump every 1.25s
    ht=0.6
    while ht < gen-1:
        add_to(buf, ht, bass_tone(0.35, mf(33), amp=0.30), pan=0)
        add_to(buf, ht+0.28, bass_tone(0.28, mf(33), amp=0.18), pan=0)
        ht+=1.25
    # metallic resonance sparse
    for _ in range(26):
        bt=float(rng.uniform(1,gen-3)); f=float(rng.uniform(700,2400))
        add_to(buf, bt, bell_tone(2.2, f, amp=0.055, inharmonic=True, decay=3), pan=float(rng.uniform(-0.8,0.8)))
    # dissonant swell layers: minor 2nd above A each 16s
    for st in [4,20,36,52]:
        seg=pad_layer(st, 9, [57,58,64,69], amp=0.10, cutoff=900, attack=3, release=3, seed=int(st))
        add_to(buf, st, seg)
    return finish_track(buf, target, 3.0, 0.85, seed=31, reverb_wet=0.5)

def duck_pad(pad_buf, kick_times, depth=0.45):
    env=np.ones(len(pad_buf))
    for kt in kick_times:
        s=int(kt*SR); ln=min(int(0.35*SR), len(env)-s)
        if ln<=0: continue
        tt=np.arange(ln)/SR
        env[s:s+ln] *= (1-depth*np.exp(-tt*7))
    return pad_buf*env[:,None]

def make_zone3():
    target=72; gen=target+3
    rng=np.random.default_rng(45)
    beat=60/100; bar=beat*4
    prog_roots=[28,28,24,26]  # E2? midi 28=E1? use root+12 for bass freq via mf(root+12)
    # pad chords per 2 bars
    pad_buf=np.zeros((int(gen*SR),2))
    chords=[[52,55,59,64],[52,55,59,64],[48,52,55,60],[50,54,57,62]]
    for i in range(0, int(gen//(bar*2))+1):
        notes=chords[(i%len(chords))]
        seg=pad_layer(i*bar*2, bar*2, notes, amp=0.40, cutoff=1600, attack=0.4, release=0.4, seed=60+i)
        add_to(pad_buf, i*bar*2, seg)
    kick_times=[i*beat for i in range(int(gen/beat)+1)]
    pad_buf=duck_pad(pad_buf, kick_times, depth=0.4)
    buf=pad_buf.copy()
    # ostinato bass 8ths
    pos=0.0; step=0
    roots_cycle=[40,40,36,38]  # E2=40 C2=36 D2=38 (midi)
    while pos < gen:
        bar_idx=int(pos//bar)
        root=roots_cycle[(bar_idx//2)%4]
        pat=[0,0,12,0,0,7,0,12]
        sem=pat[step%8]
        add_to(buf, pos, bass_tone(beat*0.48, mf(root+sem), amp=0.34, saw_mix=0.4), pan=0)
        pos+=beat/2; step+=1
    # drums
    for i,kt in enumerate(kick_times):
        if kt>=gen: break
        add_to(buf, kt, kick_tone(amp=0.55), pan=0)
        if i%4 in (1,3):
            add_to(buf, kt, snare_tone(rng, amp=0.28), pan=0)
    # hats offbeat 8ths
    ht=beat/2
    while ht<gen:
        add_to(buf, ht, hat_tone(rng, amp=0.045), pan=0.3); ht+=beat
    # metal hits at bar starts every 2 bars
    mt=0.0
    while mt<gen:
        add_to(buf, mt, metal_hit(rng, amp=0.12, base=750), pan=-0.4); mt+=bar*2
    # steam swells every 4 bars
    st=1.0
    while st<gen-3:
        seg=noise_segment(2.4, 0.07, 1800, 9000, rng, lfo_rate=0.4, lfo_depth=0.5)
        add_to(buf, st, seg); st+=bar*4
    return finish_track(buf, target, 3.0, 0.85, seed=61, reverb_wet=0.28, saturate=0.25)

def make_zone4():
    target=72; gen=target+3
    buf=np.zeros((int(gen*SR),2))
    prog=[(36,[48,51,55,60]),(32,[44,48,51,56]),(39,[51,55,58,63]),(34,[46,50,53,58]),(36,[48,51,55,60]),(29,[41,46,50,53]),(31,[43,47,50,55]),(36,[48,51,55,60]),(36,[48,51,55,60])]
    chord_seq(buf, prog, 8.0, amp=0.50, cutoff=2100, seed0=70)
    rng=np.random.default_rng(46)
    beat=60/92
    for ci,(root,notes) in enumerate(prog):
        start=ci*8.0
        # choir formant: harmonic stack root+12
        n=int(8*SR); t=np.arange(n)/SR; f0=mf(root+12)
        sig=np.zeros(n)
        for k in range(1,14):
            fr=f0*k
            a=np.exp(-((fr-650)/450)**2)+0.55*np.exp(-((fr-1150)/600)**2)+0.25*np.exp(-((fr-2600)/900)**2)
            sig += a*np.sin(2*np.pi*fr*t + k*0.7)
        sig = sig*seg_env(n,2.0,2.0)*0.055
        add_to(buf, start, sig[:,None]*np.array([0.9,1.1]), pan=0)
        # pulsing bass 8ths
        tt=start; step=0
        while tt<start+8.0 and tt<gen:
            sem=[0,0,12,0,0,10,0,7][step%8]
            add_to(buf, tt, bass_tone(beat*0.45, mf(root+sem), amp=0.26), pan=0)
            tt+=beat/2; step+=1
    # tense arp
    arp_notes=[60,63,67,72,67,63]
    at=0.5; ai=0
    while at<gen-1:
        if int(at)%2==0:
            add_to(buf, at, pluck_tone(0.5, mf(arp_notes[ai%len(arp_notes)]), amp=0.07), pan=float(-0.5+0.2*(ai%5)))
        at+=0.33; ai+=1
    return finish_track(buf, target, 3.0, 0.85, seed=71, reverb_wet=0.42, saturate=0.12)

def make_boss():
    target=64; gen=target+3
    rng=np.random.default_rng(47)
    beat=0.5; bar=2.0
    pad_buf=np.zeros((int(gen*SR),2))
    chords=[[48,51,55,60],[48,51,55,60],[44,48,51,56],[46,50,53,58]]
    for i in range(int(gen//bar)+1):
        seg=pad_layer(i*bar, bar, chords[i%4], amp=0.34, cutoff=1500, attack=0.25, release=0.35, seed=80+i)
        add_to(pad_buf, i*bar, seg)
    kick_times=[i*beat for i in range(int(gen/beat)+1)]
    pad_buf=duck_pad(pad_buf, kick_times, depth=0.5)
    buf=pad_buf.copy()
    roots=[36,36,32,34]
    pos=0.5*0; step=0
    while pos<gen:
        bar_idx=int(pos//bar); root=roots[bar_idx%4]
        pat=[0,0,12,0,0,0,10,12]
        add_to(buf, pos, bass_tone(beat*0.46, mf(root+pat[step%8]), amp=0.42, saw_mix=0.45), pan=0)
        pos+=beat/2; step+=1
    for i,kt in enumerate(kick_times):
        if kt>=gen: break
        add_to(buf, kt, kick_tone(amp=0.75), pan=0)
        if i%4 in (1,3):
            add_to(buf, kt, snare_tone(rng, amp=0.36), pan=0)
        if i%2==1:
            add_to(buf, kt, hat_tone(rng, amp=0.07, dur=0.05), pan=0.4)
    # alarm stabs every 2 bars
    at=0.0; ai=0
    while at<gen:
        seg=pad_layer(at, 0.55, [60,61,67], amp=0.30, cutoff=3200, attack=0.03, release=0.25, seed=90+ai)
        add_to(buf, at, seg); at+=bar*2; ai+=1
    # riser noise every 8 bars short
    rt=0.0
    while rt<gen-2:
        seg=noise_segment(1.8, 0.05, 800, 8000, rng, lfo_rate=1.2, lfo_depth=0.6)
        add_to(buf, rt, seg); rt+=bar*4
    return finish_track(buf, target, 3.0, 0.85, seed=81, reverb_wet=0.22, saturate=0.35)

def make_ending():
    target=60; gen=target+3
    buf=np.zeros((int(gen*SR),2))
    prog=[(41,[53,57,60,65]),(36,[48,52,55,60]),(38,[50,53,57,60]),(34,[46,50,53,58]),(41,[53,57,60,65]),(36,[48,52,55,60]),(34,[46,50,53,58]),(36,[48,52,55,60]),(41,[53,57,60,65])]
    chord_seq(buf, prog, 7.0, amp=0.50, cutoff=2400, seed0=100)
    rng=np.random.default_rng(48)
    for ci,(root,notes) in enumerate(prog):
        start=ci*7.0
        n=int(7*SR); t=np.arange(n)/SR
        s=np.sin(2*np.pi*mf(root)*t)*0.20+np.sin(2*np.pi*mf(root+7)*t)*0.06
        add_to(buf, start, s*seg_env(n,1.0,1.0), pan=0)
        # bell arp ascending pattern
        seq=list(notes)+[notes[-1]+12, notes[-1], notes[1]+12]
        for si,note in enumerate(seq):
            bt=start+0.6+si*0.78
            if bt<start+6.8:
                add_to(buf, bt, bell_tone(2.0, mf(note+12), amp=0.09), pan=float(-0.6+si*0.15))
        # shimmer sparse
        for _ in range(2):
            bt=start+rng.uniform(1,6)
            add_to(buf, bt, bell_tone(1.6, mf(int(rng.choice(notes))+24), amp=0.035, decay=5), pan=float(rng.uniform(-0.8,0.8)))
    return finish_track(buf, target, 3.0, 0.85, seed=101, reverb_wet=0.48)

def make_death():
    target=12; gen=target+2
    buf=np.zeros((int(gen*SR),2))
    seg=pad_layer(0, gen, [38,50,53,57], amp=0.55, cutoff=900, attack=2.5, release=2.0, seed=110, buf_len=len(buf))
    add_to(buf, 0, seg)
    n=len(buf); t=np.arange(n)/SR
    drone=((np.sin(2*np.pi*mf(26)*t)*0.22+np.sin(2*np.pi*mf(33)*t)*0.08)*seg_env(n,1.5,1.5))[:,None]
    buf+=drone
    add_to(buf, 0.8, bell_tone(4.0, mf(50), amp=0.10), pan=0)
    add_to(buf, 6.0, bell_tone(3.0, mf(45), amp=0.06), pan=0.2)
    return finish_track(buf, target, 2.0, 0.80, seed=111, reverb_wet=0.5)

def do_music():
    makers=[("title",make_title),("zone1",make_zone1),("zone2",make_zone2),("zone3",make_zone3),("zone4",make_zone4),("boss",make_boss),("ending",make_ending),("death",make_death)]
    for name,fn in makers:
        x=fn()
        save_track(name, x, MUSIC_OUT, 0.85)

# ---------------- AMBIENCE ----------------
def drip(buf, t, pan, amp=0.12, f0=1300):
    dur=0.14; n=int(dur*SR); tt=np.arange(n)/SR
    f=f0*np.exp(-tt*18)+400
    phase=np.cumsum(f)/SR
    sig=np.sin(2*np.pi*phase)*np.exp(-tt*22)*amp*smoothstep(tt/0.003)
    add_to(buf, t, sig, pan=pan)
    add_to(buf, t+0.34, sig*0.45, pan=pan)
    add_to(buf, t+0.69, sig*0.22, pan=pan)

def creak(buf, t, pan, amp=0.08, dur=1.4):
    n=int(dur*SR); tt=np.arange(n)/SR
    f=190+130*np.sin(np.pi*np.clip(tt/dur,0,1)) + 18*np.sin(2*np.pi*7*tt)
    phase=np.cumsum(f)/SR
    env=np.sin(np.pi*np.clip(tt/dur,0,1))**1.5 * (0.7+0.3*np.sin(2*np.pi*9*tt))
    sig=(np.sin(2*np.pi*phase)+0.4*np.sin(2*np.pi*phase*2.71))*env*amp
    add_to(buf, t, sig, pan=pan)

def make_rain():
    target=20; gen=target+2; rng=np.random.default_rng(201)
    buf=noise_segment(gen, 0.55, 400, 8500, rng, lfo_rate=0.11, lfo_depth=0.25)
    # patter bursts
    for _ in range(120):
        bt=float(rng.uniform(0,gen-0.1)); ln=int(rng.integers(120,900)); amp=float(rng.uniform(0.03,0.13))
        seg=rng.standard_normal(ln)*np.exp(-np.arange(ln)/180)*amp
        add_to(buf, bt, seg, pan=float(rng.uniform(-0.9,0.9)))
    for _ in range(18):
        drip(buf, float(rng.uniform(0.5,gen-1)), float(rng.uniform(-0.7,0.7)), amp=0.10)
    return finish_track(buf, target, 2.0, 0.45, seed=202, reverb_wet=0.18)

def make_wind():
    target=20; gen=target+2; rng=np.random.default_rng(203)
    buf=np.zeros((int(gen*SR),2))
    seg=noise_segment(gen, 0.6, 60, 650, rng, lfo_rate=0.07, lfo_depth=0.55)
    buf+=seg
    seg2=noise_segment(gen, 0.18, 300, 2200, rng, lfo_rate=0.13, lfo_depth=0.5)
    buf+=seg2
    for t0 in [2.0,8.5,14.5]:
        creak(buf, t0, float(rng.uniform(-0.5,0.5)), amp=0.07)
    return finish_track(buf, target, 2.0, 0.45, seed=204, reverb_wet=0.30)

def make_canal():
    target=20; gen=target+2; rng=np.random.default_rng(205)
    buf=np.zeros((int(gen*SR),2))
    n=len(buf); t=np.arange(n)/SR
    hollow=((np.sin(2*np.pi*mf(45)*t)*0.20+np.sin(2*np.pi*mf(52)*t)*0.05+np.sin(2*np.pi*mf(57)*t)*0.03)*seg_env(n,1.5,1.5))[:,None]
    buf+=hollow*np.array([0.9,1.1])
    add_to(buf, 0, noise_segment(gen, 0.10, 200, 1200, rng, lfo_rate=0.09, lfo_depth=0.4))
    for _ in range(26):
        drip(buf, float(rng.uniform(0.3,gen-1.2)), float(rng.uniform(-0.8,0.8)), amp=0.14, f0=float(rng.uniform(900,1600)))
    return finish_track(buf, target, 2.0, 0.45, seed=206, reverb_wet=0.55)

def make_foundry():
    target=20; gen=target+2; rng=np.random.default_rng(207)
    buf=np.zeros((int(gen*SR),2))
    n=len(buf); t=np.arange(n)/SR
    hum=((np.sin(2*np.pi*50*t)*0.25+np.sin(2*np.pi*100*t)*0.14+np.sin(2*np.pi*150*t)*0.06)*seg_env(n,0.8,0.8))[:,None]
    buf+=hum
    add_to(buf, 0, noise_segment(gen, 0.16, 120, 900, rng, lfo_rate=0.5, lfo_depth=0.35))
    # rhythmic distant clank every 2s
    ct=1.0
    while ct<gen-1:
        add_to(buf, ct, metal_hit(rng, amp=0.13, base=620), pan=-0.5)
        add_to(buf, ct+0.35, metal_hit(rng, amp=0.07, base=880), pan=0.4)
        ct+=2.0
    # steam hiss swells every 5s
    st=0.5
    while st<gen-2:
        seg=noise_segment(2.0, 0.10, 2500, 9000, rng, lfo_rate=0.6, lfo_depth=0.6)
        add_to(buf, st, seg); st+=5.0
    return finish_track(buf, target, 2.0, 0.45, seed=208, reverb_wet=0.35)

def make_fire():
    target=15; gen=target+2; rng=np.random.default_rng(209)
    buf=np.zeros((int(gen*SR),2))
    add_to(buf, 0, noise_segment(gen, 0.30, 60, 700, rng, lfo_rate=0.23, lfo_depth=0.45))
    # crackle bursts many
    for _ in range(520):
        bt=float(rng.uniform(0,gen-0.2)); ln=int(rng.integers(30,1400))
        amp=float(rng.uniform(0.02,0.30))
        seg=rng.standard_normal(ln)*np.exp(-np.arange(ln)/float(rng.uniform(40,300)))*amp
        seg=fft_filter(seg, lp=5200)
        add_to(buf, bt, seg, pan=float(rng.uniform(-0.8,0.8)))
    return finish_track(buf, target, 2.0, 0.45, seed=210, reverb_wet=0.12)

def make_static():
    target=10; gen=target+2; rng=np.random.default_rng(211)
    buf=noise_segment(gen, 0.55, 700, 4200, rng, lfo_rate=0.31, lfo_depth=0.25)
    n=len(buf); t=np.arange(n)/SR
    hum=np.sin(2*np.pi*120*t)*0.03
    buf+=hum[:,None]
    for _ in range(40):
        bt=float(rng.uniform(0,gen-0.1)); ln=int(rng.integers(20,250))
        seg=rng.standard_normal(ln)*np.exp(-np.arange(ln)/35)*float(rng.uniform(0.05,0.25))
        add_to(buf, bt, seg, pan=0)
    return finish_track(buf, target, 2.0, 0.45, seed=212, reverb_wet=0.0)

def do_amb():
    makers=[("rain",make_rain),("wind",make_wind),("canal",make_canal),("foundry",make_foundry),("fire",make_fire),("static",make_static)]
    for name,fn in makers:
        x=fn()
        save_track(name, x, AMB_OUT, 0.45)

if __name__=="__main__":
    ap=argparse.ArgumentParser(); ap.add_argument("mode", nargs="?", default="all", choices=["all","voice","music","amb"])
    a=ap.parse_args(); t0=time.time()
    if a.mode in ("all","voice"): do_voice()
    if a.mode in ("all","music"): do_music()
    if a.mode in ("all","amb"): do_amb()
    print("AUDIO_DONE elapsed=%.1fs" % (time.time()-t0))
