"""
Generates realistic multi-layered horror audio assets (.wav) for Shift Terakhir (Godot 4).
Uses physical/modal synthesis, multi-band filtering, and Schroeder room reverb so every sound
feels grounded, atmospheric, and authentic for Fears to Fathom-style psychological horror.
"""
import os
import wave
import numpy as np

SR = 44100
OUT_DIR = r"C:\Users\wisnu\.gemini\antigravity\scratch\shift-terakhir-godot\assets\audio"
os.makedirs(OUT_DIR, exist_ok=True)


def save_wav(name: str, samples: np.ndarray, sr: int = SR):
    samples = np.asarray(samples, dtype=np.float64)
    peak = np.max(np.abs(samples))
    if peak > 0.96:
        samples = samples * (0.94 / peak)
    pcm = np.clip(samples * 32767.0, -32767, 32767).astype(np.int16)
    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())
    print(f"Wrote {path} ({len(samples)/sr:.2f}s)")


def lowpass(x: np.ndarray, cutoff: float, sr: int = SR) -> np.ndarray:
    rc = 1.0 / (2.0 * np.pi * cutoff)
    dt = 1.0 / sr
    a = dt / (rc + dt)
    y = np.empty_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev += a * (x[i] - prev)
        y[i] = prev
    return y


def highpass(x: np.ndarray, cutoff: float, sr: int = SR) -> np.ndarray:
    return x - lowpass(x, cutoff, sr)


def bandpass(x: np.ndarray, lo: float, hi: float, sr: int = SR) -> np.ndarray:
    return lowpass(highpass(x, lo, sr), hi, sr)


def add_room_reverb(x: np.ndarray, decay: float = 0.35, wet: float = 0.28) -> np.ndarray:
    out = x.copy()
    for delay_ms, gain in [(23, 0.55), (37, 0.42), (59, 0.31), (89, 0.22), (131, 0.14)]:
        d = int(SR * delay_ms / 1000.0)
        if d < len(x):
            buf = np.zeros_like(x)
            buf[d:] = x[:-d] * gain * decay
            out += lowpass(buf, 2800.0) * wet
    return out


def make_loop_seamless(x: np.ndarray, fade_sec: float = 0.35) -> np.ndarray:
    n = int(SR * fade_sec)
    if n * 2 >= len(x):
        return x
    fade_in = np.linspace(0.0, 1.0, n)
    fade_out = np.linspace(1.0, 0.0, n)
    body = x[:-n].copy()
    body[:n] = body[:n] * fade_in + x[-n:] * fade_out
    return body


def gen_rain_canopy():
    """Soft, natural, organic rainfall without harsh static or synthetic sine pings."""
    rng = np.random.default_rng(205)
    dur = 11.2
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    white = rng.standard_normal(n)

    # True warm pink-ish rain bed (cascaded soft lowpass, zero harsh >2.4kHz static hiss)
    pink = np.zeros(n)
    b0 = b1 = b2 = b3 = 0.0
    for i in range(n):
        w = white[i]
        b0 = 0.997 * b0 + w * 0.029
        b1 = 0.985 * b1 + w * 0.032
        b2 = 0.950 * b2 + w * 0.048
        b3 = 0.850 * b3 + w * 0.080
        pink[i] = b0 + b1 + b2 + b3

    # Warm distant rain wash (two gentle passes -> 12dB/oct natural roll-off)
    bed_low = lowpass(lowpass(pink, 380.0), 420.0) * 0.55
    bed_mid = lowpass(highpass(pink, 260.0), 1850.0) * 0.42
    # Gentle organic swell so it never sounds mechanical
    swell = 0.90 + 0.06 * np.sin(2 * np.pi * (1.0 / dur) * t) + 0.04 * np.sin(2 * np.pi * (2.0 / dur) * t + 1.1)
    y = (bed_low + bed_mid) * swell

    # Natural soft raindrop patters made from tiny band-limited noise bursts (NO sine waves!)
    drop_len = int(SR * 0.022)
    t_d = np.linspace(0, 0.022, drop_len, endpoint=False)
    for _ in range(220):
        pos = rng.integers(0, n - drop_len)
        burst = lowpass(rng.standard_normal(drop_len), rng.uniform(650.0, 1450.0))
        env = np.exp(-t_d * rng.uniform(180.0, 320.0)) * np.sin(np.pi * t_d / 0.022)
        y[pos:pos + drop_len] += burst * env * rng.uniform(0.05, 0.14)

    y = lowpass(y, 2600.0)
    y = make_loop_seamless(y, 0.6)
    save_wav("amb_rain_canopy", y * 0.42)


def gen_fridge_hum():
    dur = 4.5
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Indonesian 50Hz AC mains hum + harmonics + fluorescent ballast buzz
    y = (
        0.40 * np.sin(2 * np.pi * 50.0 * t)
        + 0.32 * np.sin(2 * np.pi * 100.0 * t)
        + 0.16 * np.sin(2 * np.pi * 150.0 * t)
        + 0.09 * np.sin(2 * np.pi * 200.0 * t)
        + 0.04 * np.sin(2 * np.pi * 300.0 * t)
    )
    # Slow compressor wobble
    y *= 0.88 + 0.12 * np.sin(2 * np.pi * 0.444 * t)
    rng = np.random.default_rng(102)
    y += bandpass(rng.standard_normal(len(t)), 200, 900) * 0.04
    y = make_loop_seamless(y, 0.3)
    save_wav("amb_fridge_hum", y * 0.25)


def gen_radio_static():
    rng = np.random.default_rng(103)
    dur = 6.4
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    # Distant muffled late-night radio chord + AM crackle
    chords = (
        0.18 * np.sin(2 * np.pi * 196.0 * t)
        + 0.14 * np.sin(2 * np.pi * 246.94 * t)
        + 0.12 * np.sin(2 * np.pi * 293.66 * t)
    ) * (0.65 + 0.35 * np.sin(2 * np.pi * 0.33 * t))
    chords = bandpass(chords, 380, 1800)
    crackle = bandpass(rng.standard_normal(n), 900, 4200) * 0.11
    for _ in range(90):
        pos = rng.integers(0, n - 40)
        crackle[pos:pos + 25] += rng.uniform(-0.35, 0.35)
    y = make_loop_seamless(chords + crackle, 0.4)
    save_wav("amb_radio_low", y * 0.25)


def gen_tension_drone():
    rng = np.random.default_rng(104)
    dur = 8.4
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    sub = 0.55 * np.sin(2 * np.pi * 41.2 * t) + 0.35 * np.sin(2 * np.pi * 43.0 * t)
    eerie = 0.18 * np.sin(2 * np.pi * 82.4 * t + 1.2 * np.sin(2 * np.pi * 0.25 * t))
    air = lowpass(rng.standard_normal(n), 180.0) * 0.45
    y = make_loop_seamless(sub + eerie + air, 0.4)
    save_wav("amb_tension_drone", y * 0.55)


def gen_door_chime():
    # Classic Indonesian minimarket electronic "Ting-Nong!" (E5 -> C5)
    dur = 1.25
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    y = np.zeros_like(t)
    t1 = t
    note1 = (np.sin(2 * np.pi * 659.25 * t1) + 0.35 * np.sin(2 * np.pi * 1318.5 * t1)) * np.exp(-t1 * 4.5)
    y += note1 * (t < 0.6)
    shift = int(SR * 0.28)
    t2 = t[:-shift]
    note2 = (np.sin(2 * np.pi * 523.25 * t2) + 0.30 * np.sin(2 * np.pi * 1046.5 * t2)) * np.exp(-t2 * 3.8)
    y[shift:] += note2
    y = add_room_reverb(y, 0.45, 0.35)
    save_wav("sfx_door_chime", y * 0.65)


def gen_barcode_beep():
    dur = 0.16
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.minimum(1.0, t / 0.004) * np.minimum(1.0, (dur - t) / 0.012)
    y = (np.sin(2 * np.pi * 2450.0 * t) + 0.15 * np.sin(2 * np.pi * 4900.0 * t)) * env
    save_wav("sfx_barcode_beep", y * 0.55)


def gen_phone_notif():
    # Realistic phone double-vibrate + subtle modern chat ping
    dur = 0.72
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    vib_env = ((t > 0.02) & (t < 0.18)).astype(float) + ((t > 0.24) & (t < 0.40)).astype(float)
    vib = (np.sin(2 * np.pi * 155.0 * t) + 0.45 * np.sin(2 * np.pi * 310.0 * t)) * vib_env * 0.38
    ping_t = np.maximum(0.0, t - 0.04)
    ping = (
        np.sin(2 * np.pi * 1174.66 * ping_t) * np.exp(-ping_t * 14.0) * 0.45
        + np.sin(2 * np.pi * 1567.98 * np.maximum(0, t - 0.13)) * np.exp(-np.maximum(0, t - 0.13) * 12.0) * (t >= 0.13) * 0.52
    )
    save_wav("sfx_phone_notif", vib + ping)


def gen_footstep_dry():
    rng = np.random.default_rng(201)
    dur = 0.22
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Heel impact + sole tap on ceramic tile
    heel = lowpass(rng.standard_normal(len(t)), 240.0) * np.exp(-t * 36.0) * 1.4
    click = bandpass(rng.standard_normal(len(t)), 850.0, 2600.0) * np.exp(-t * 58.0) * 0.45
    tap_t = np.maximum(0, t - 0.045)
    toe = bandpass(rng.standard_normal(len(t)), 500.0, 1900.0) * np.exp(-tap_t * 48.0) * (t >= 0.045) * 0.38
    y = add_room_reverb(heel + click + toe, 0.25, 0.22)
    save_wav("sfx_footstep_dry", y * 0.75)


def gen_footstep_wet():
    rng = np.random.default_rng(202)
    dur = 0.34
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Heavy wet boot thud + rubber squeak on ceramic floor
    thud = lowpass(rng.standard_normal(len(t)), 160.0) * np.exp(-t * 24.0) * 2.1
    squelch = bandpass(rng.standard_normal(len(t)), 1100.0, 4200.0) * np.exp(-np.maximum(0, t - 0.025) * 28.0) * (t >= 0.025) * 0.65
    squeak_t = np.maximum(0, t - 0.06)
    squeak_f = 1850.0 - 420.0 * squeak_t
    squeak = np.sin(2 * np.pi * squeak_f * squeak_t) * np.exp(-squeak_t * 26.0) * (t >= 0.06) * 0.16
    y = add_room_reverb(thud + squelch + squeak, 0.42, 0.35)
    save_wav("sfx_footstep_wet", y * 0.85)


def gen_bucket_crash():
    rng = np.random.default_rng(203)
    dur = 1.4
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    impact = lowpass(rng.standard_normal(len(t)), 320.0) * np.exp(-t * 9.0) * 1.6
    rattle = (
        np.sin(2 * np.pi * 248.0 * t) * np.exp(-t * 5.2) * 0.45
        + np.sin(2 * np.pi * 412.0 * t) * np.exp(-t * 7.5) * 0.35
        + np.sin(2 * np.pi * 689.0 * t) * np.exp(-t * 9.5) * 0.28
        + bandpass(rng.standard_normal(len(t)), 600, 3800) * np.exp(-t * 6.5) * 0.75
    )
    # Secondary bounce at 0.24s & 0.46s
    y = impact + rattle
    for off, amp in [(0.24, 0.55), (0.46, 0.28)]:
        s = int(SR * off)
        y[s:] += rattle[:-s] * amp
    y = add_room_reverb(y, 0.6, 0.45)
    save_wav("sfx_bucket_crash", y * 0.9)


def gen_power_out():
    rng = np.random.default_rng(204)
    dur = 1.6
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Heavy mechanical MCB breaker slam ("JEGLEK!")
    clack = bandpass(rng.standard_normal(len(t)), 300, 2600) * np.exp(-t * 42.0) * 1.8
    thump = np.sin(2 * np.pi * 78.0 * t) * np.exp(-t * 16.0) * 1.1
    # Fluorescent ballast powering down pitch sweep
    f_down = 280.0 * np.exp(-t * 2.2) + 28.0
    phase = 2 * np.pi * np.cumsum(f_down) / SR
    whine = np.sin(phase) * np.exp(-t * 2.3) * 0.35
    y = add_room_reverb(clack + thump + whine, 0.5, 0.35)
    save_wav("sfx_power_out", y * 0.92)


def gen_vhs_static():
    rng = np.random.default_rng(205)
    dur = 0.75
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.minimum(1.0, t / 0.02) * np.minimum(1.0, (dur - t) / 0.12)
    noise = bandpass(rng.standard_normal(len(t)), 350, 6800) * 0.7
    buzz = np.sin(2 * np.pi * 50.0 * t) * 0.25 + np.sin(2 * np.pi * 150.0 * t) * 0.12
    save_wav("sfx_vhs_static", (noise + buzz) * env * 0.65)


def gen_heartbeat():
    # Single realistic "lub-dub" pulse (triggered rhythmically by danger level)
    dur = 0.62
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    lub = np.sin(2 * np.pi * (58.0 - 20.0 * t) * t) * np.exp(-t * 16.0) * 1.0
    t2 = np.maximum(0.0, t - 0.19)
    dub = np.sin(2 * np.pi * (50.0 - 16.0 * t2) * t2) * np.exp(-t2 * 18.0) * (t >= 0.19) * 0.78
    save_wav("sfx_heartbeat", (lub + dub) * 0.9)


def gen_door_knock():
    # Three eerie heavy knocks on hollow wooden kost door
    rng = np.random.default_rng(206)
    dur = 1.65
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    y = np.zeros_like(t)
    for k_time, amp in [(0.05, 0.95), (0.52, 1.0), (0.98, 0.88)]:
        tk = np.maximum(0.0, t - k_time)
        mask = (t >= k_time).astype(float)
        wood = (
            np.sin(2 * np.pi * 145.0 * tk) * np.exp(-tk * 28.0) * 0.9
            + np.sin(2 * np.pi * 295.0 * tk) * np.exp(-tk * 42.0) * 0.55
            + bandpass(rng.standard_normal(len(t)), 350, 1600) * np.exp(-tk * 50.0) * 0.6
        ) * mask * amp
        y += wood
    y = add_room_reverb(y, 0.55, 0.4)
    save_wav("sfx_door_knock", y * 0.9)


def gen_door_rattle():
    # Metallic doorknob being twisted / tried from outside
    rng = np.random.default_rng(207)
    dur = 1.25
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    y = np.zeros_like(t)
    for off, amp in [(0.06, 0.7), (0.24, 0.9), (0.48, 0.85), (0.76, 1.0)]:
        tk = np.maximum(0.0, t - off)
        mask = (t >= off).astype(float)
        metal = (
            np.sin(2 * np.pi * 840.0 * tk) * np.exp(-tk * 32.0) * 0.45
            + np.sin(2 * np.pi * 1480.0 * tk) * np.exp(-tk * 48.0) * 0.35
            + bandpass(rng.standard_normal(len(t)), 500, 3200) * np.exp(-tk * 38.0) * 0.65
            + np.sin(2 * np.pi * 120.0 * tk) * np.exp(-tk * 24.0) * 0.5
        ) * mask * amp
        y += metal
    y = add_room_reverb(y, 0.4, 0.3)
    save_wav("sfx_door_rattle", y * 0.85)


def gen_police_siren():
    dur = 4.0
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Realistic wail siren looping seamlessly
    freq = 680.0 + 340.0 * (0.5 - 0.5 * np.cos(2 * np.pi * 0.5 * t))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    siren = np.sin(phase) * 0.65 + 0.25 * np.sin(2 * phase)
    siren = lowpass(siren, 2200.0)  # Muffled through glass/rain outside
    siren = add_room_reverb(siren, 0.45, 0.3)
    save_wav("sfx_police_siren", make_loop_seamless(siren, 0.25) * 0.65)


def gen_caught_stinger():
    rng = np.random.default_rng(208)
    dur = 1.9
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Dissonant horror brass/string stab + sub impact + sharp VHS screech
    stab = (
        np.sin(2 * np.pi * 55.0 * t) * 0.9
        + np.sin(2 * np.pi * 116.54 * t) * 0.55
        + np.sin(2 * np.pi * 123.47 * t) * 0.55
        + np.sin(2 * np.pi * 466.16 * t) * 0.4
        + np.sin(2 * np.pi * 493.88 * t) * 0.42
    ) * np.exp(-t * 1.45)
    burst = bandpass(rng.standard_normal(len(t)), 250, 5500) * np.exp(-t * 4.5) * 0.95
    y = np.tanh((stab + burst) * 1.7)
    y = add_room_reverb(y, 0.65, 0.4)
    save_wav("sfx_caught_stinger", y * 0.95)


def gen_text_blip():
    dur = 0.045
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    y = np.sin(2 * np.pi * 540.0 * t) * np.exp(-t * 95.0)
    save_wav("sfx_text_blip", y * 0.35)


def gen_interact_click():
    rng = np.random.default_rng(209)
    dur = 0.09
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    y = (
        np.sin(2 * np.pi * 620.0 * t) * np.exp(-t * 70.0) * 0.5
        + bandpass(rng.standard_normal(len(t)), 900, 3200) * np.exp(-t * 95.0) * 0.45
    )
    save_wav("sfx_interact_click", y * 0.6)


def gen_night_crickets():
    """Dry tropical Indonesian midnight ambience: crickets + soft warm breeze (NO rain!)."""
    rng = np.random.default_rng(301)
    dur = 8.4
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    # Soft night air breeze
    breeze = lowpass(rng.standard_normal(n), 280.0) * 0.14 * (0.7 + 0.3 * np.sin(2 * np.pi * 0.25 * t))
    crickets = np.zeros(n, dtype=np.float64)
    # Two layered tropical cricket rhythms (4.2 kHz and 4.9 kHz)
    for freq, rate, phase_off, amp in [(4250.0, 2.8, 0.0, 0.11), (4880.0, 3.3, 1.4, 0.08)]:
        pulse = np.maximum(0.0, np.sin(2 * np.pi * rate * t + phase_off)) ** 4
        chirp = (0.5 + 0.5 * np.sin(2 * np.pi * 24.0 * t)) * pulse
        crickets += np.sin(2 * np.pi * freq * t) * chirp * amp
    y = make_loop_seamless(breeze + crickets, 0.4)
    save_wav("amb_night_crickets", y * 0.55)


def gen_wind_gust():
    """Eerie dry midnight wind sweeping across empty streets & corridors."""
    rng = np.random.default_rng(302)
    dur = 8.4
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    raw = rng.standard_normal(n)
    gust_env = 0.45 + 0.55 * (0.5 - 0.5 * np.cos(2 * np.pi * 0.25 * t))
    wind_lo = lowpass(raw, 340.0) * 0.55 * gust_env
    howl = bandpass(raw, 420.0, 920.0) * 0.22 * (gust_env ** 1.5)
    y = make_loop_seamless(wind_lo + howl, 0.4)
    save_wav("amb_wind_gust", y * 0.58)


def gen_distant_dog():
    """Eerie distant midnight dog howl from an Indonesian neighborhood alley."""
    dur = 2.6
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    f = 340.0 + 135.0 * np.sin(np.pi * np.clip(t / 1.5, 0, 1)) - 65.0 * np.clip((t - 1.2) / 1.4, 0, 1)
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(phase) * 0.65 + np.sin(2 * phase) * 0.24 + np.sin(3 * phase) * 0.08) * env
    y = lowpass(y, 1200.0)
    y = add_room_reverb(y, 0.75, 0.55)
    save_wav("sfx_distant_dog", y * 0.42)


def gen_car_passby():
    """Lone late-night car speeding past the highway outside Jaya Mart."""
    rng = np.random.default_rng(303)
    dur = 3.2
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.exp(-((t - 1.55) ** 2) / 0.38)
    doppler_f = 135.0 - 48.0 * np.tanh((t - 1.55) * 1.6)
    phase = 2 * np.pi * np.cumsum(doppler_f) / SR
    engine = (np.sin(phase) * 0.45 + np.sin(2 * phase) * 0.22) * env
    tire = bandpass(rng.standard_normal(n), 220.0, 1400.0) * env * 0.55
    save_wav("sfx_car_passby", lowpass(engine + tire, 1600.0) * 0.55)


def gen_paper_rustle():
    """Crisp realistic paper/envelope/logbook rustle when inspecting clues."""
    rng = np.random.default_rng(304)
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = (np.sin(np.pi * t / dur) ** 0.7) * (0.55 + 0.45 * np.sin(2 * np.pi * 11.0 * t))
    y = bandpass(rng.standard_normal(len(t)), 1400.0, 6200.0) * env
    save_wav("sfx_paper_rustle", y * 0.65)


if __name__ == "__main__":
    gen_rain_canopy()
    gen_fridge_hum()
    gen_radio_static()
    gen_tension_drone()
    gen_door_chime()
    gen_barcode_beep()
    gen_phone_notif()
    gen_footstep_dry()
    gen_footstep_wet()
    gen_bucket_crash()
    gen_power_out()
    gen_vhs_static()
    gen_heartbeat()
    gen_door_knock()
    gen_door_rattle()
    gen_police_siren()
    gen_caught_stinger()
    gen_text_blip()
    gen_interact_click()
    gen_night_crickets()
    gen_wind_gust()
    gen_distant_dog()
    gen_car_passby()
    gen_paper_rustle()
    print("All 24 horror & dynamic weather audio files generated!")
