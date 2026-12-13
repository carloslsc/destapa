"""Genera los sonidos y la música de Destapa (assets/sounds/*.wav).

Todo se sintetiza aquí, sin muestras externas: marimba, arpa, flauta,
guitarra (cuerda pulsada Karplus-Strong), trompeta, violín, acordeón,
clarinete, piano, guitarrón, güiro, tumbadora, campanita y ruido. Solo usa la
biblioteca estándar de Python.

    python tool/make_sounds.py              # todo
    python tool/make_sounds.py ui           # solo un grupo (ver JOBS)

Cada nota termina con un desvanecido corto: cortarla de golpe produce un
chasquido.
"""

import math
import os
import random
import struct
import wave

SR = 22050

# La música se guarda a 16 kHz: así cada tema cabe en 1 MB, el límite de
# SoundPool, que en Android la repite sin hueco al volver al inicio.
MUSIC_SR = 16000
MUSIC_MAX_BYTES = 1024 * 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
TAU = 2 * math.pi


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def silence(seconds):
    return [0.0] * int(seconds * SR)


def mix(buf, at, samples, gain=1.0):
    """Suma [samples] en [buf] desde el segundo [at] (lo que sobra se corta)."""
    start = int(at * SR)
    end = min(len(buf), start + len(samples))
    for j in range(start, end):
        buf[j] += samples[j - start] * gain


def fade_out(out, seconds=0.025):
    """Desvanece el final de una nota (sin chasquido)."""
    n = len(out)
    k = min(n, int(seconds * SR))
    for i in range(n - k, n):
        out[i] *= (n - i) / k
    return out


# --- Instrumentos -----------------------------------------------------------


def marimba(f, dur=0.6, vel=1.0, soft=False):
    n = int(dur * SR)
    out = [0.0] * n
    body = 0.45 if f < 400 else 0.32
    over = 0.12 if soft else 0.3
    for i in range(n):
        t = i / SR
        a = min(1.0, t / (0.005 if soft else 0.002))
        out[i] = vel * a * (
            math.sin(TAU * f * t) * math.exp(-t / body)
            + over * math.sin(TAU * f * 3.93 * t) * math.exp(-t / 0.04)
            + (0 if soft else 0.1) * math.sin(TAU * f * 9.2 * t) * math.exp(-t / 0.012)
        )
    return fade_out(out)


def harp(f, dur=1.2, vel=1.0):
    """Cuerda suave, sin ruido: fundamental y dos armónicos que se apagan."""
    n = int(dur * SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.004)
        out[i] = vel * a * (
            math.sin(TAU * f * t) * math.exp(-t / 0.7)
            + 0.25 * math.sin(TAU * 2 * f * t) * math.exp(-t / 0.3)
            + 0.08 * math.sin(TAU * 3 * f * t) * math.exp(-t / 0.15)
        )
    return fade_out(out, 0.06)


def soft_bass(f, dur=0.9, vel=1.0):
    n = int(dur * SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.02)
        out[i] = vel * a * math.exp(-t / 0.45) * (
            math.sin(TAU * f * t) + 0.25 * math.sin(TAU * 2 * f * t)
        )
    return fade_out(out, 0.08)


def flute(f, dur, vel=1.0):
    n = int(dur * SR)
    out = [0.0] * n
    rnd = random.Random(int(f))
    phase = 0.0
    breath = 0.0
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.06) * min(1.0, (dur - t) / 0.1)
        vib = 1 + 0.004 * math.sin(TAU * 5 * t) * min(1.0, t / 0.3)
        phase += TAU * f * vib / SR
        breath = 0.97 * breath + 0.03 * rnd.uniform(-1, 1)
        out[i] = vel * max(0.0, a) * (
            math.sin(phase) + 0.12 * math.sin(2 * phase) + 0.6 * breath
        )
    return out


def pluck(f, dur=0.8, vel=1.0, decay=0.996, seed=None):
    """Cuerda pulsada (Karplus-Strong), para los efectos."""
    n = int(dur * SR)
    size = max(2, int(round(SR / f)))
    rnd = random.Random(seed if seed is not None else int(f * 100))
    ring = [rnd.uniform(-1, 1) for _ in range(size)]
    for _ in range(2):
        ring = [(ring[k] + ring[k - 1]) * 0.5 for k in range(size)]
    out = [0.0] * n
    for i in range(n):
        k = i % size
        x = ring[k]
        out[i] = x * vel
        ring[k] = decay * 0.5 * (x + ring[(k + 1) % size])
    return fade_out(out, 0.04)


def strum(notes, at, buf, gap=0.014, dur=0.9, vel=0.5, decay=0.996, up=False):
    order = list(reversed(notes)) if up else notes
    for k, m in enumerate(order):
        mix(buf, at + k * gap, pluck(midi(m), dur, vel, decay, seed=m * 7 + k))


def brass(f, dur, vel=1.0, harmonics=8, vibrato=0.0, bright=1.0):
    n = int(dur * SR)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.03) * min(1.0, (dur - t) / 0.06)
        vib = 1 + vibrato * math.sin(TAU * 5.5 * t) * min(1.0, t / 0.25)
        phase += TAU * f * vib / SR
        b = bright * (0.6 + 0.4 * min(1.0, t / 0.08))
        s = 0.0
        for h in range(1, harmonics + 1):
            s += math.sin(phase * h) * (b ** (h - 1)) / h
        out[i] = vel * max(0.0, a) * s
    return out


def violin(f, dur, vel=1.0):
    """Violín: diente de sierra suave (armónicos que se apagan), arco que
    entra despacio y vibrato que aparece después del ataque."""
    n = int(dur * SR)
    out = [0.0] * n
    rnd = random.Random(int(f * 3))
    phase = 0.0
    bow = 0.0
    amps = [(h, 0.85 ** (h - 1) / h) for h in range(1, 9)]
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.07) * min(1.0, (dur - t) / 0.08)
        vib = 1 + 0.006 * math.sin(TAU * 5.6 * t) * min(1.0, max(0.0, t - 0.08) / 0.2)
        phase += TAU * f * vib / SR
        bow = 0.9 * bow + 0.1 * rnd.uniform(-1, 1)
        s = 0.0
        for h, g in amps:
            s += g * math.sin(phase * h)
        out[i] = vel * max(0.0, a) * (s + 0.08 * bow)
    return out


def reed(f, dur, vel=1.0):
    """Acordeón: dos lengüetas un poco desafinadas entre sí (el "temblor")."""
    n = int(dur * SR)
    out = [0.0] * n
    p1 = p2 = 0.0
    amps = [(h, (1.0 if h % 2 else 0.55) / h) for h in range(1, 8)]
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.025) * min(1.0, (dur - t) / 0.04)
        p1 += TAU * f / SR
        p2 += TAU * f * 1.0045 / SR
        s = 0.0
        for h, g in amps:
            s += g * (math.sin(p1 * h) + math.sin(p2 * h))
        out[i] = vel * max(0.0, a) * 0.5 * s
    return out


def clarinet(f, dur, vel=1.0):
    """Clarinete: casi solo armónicos impares, cálido."""
    n = int(dur * SR)
    out = [0.0] * n
    rnd = random.Random(int(f * 5))
    phase = 0.0
    breath = 0.0
    amps = [(1, 1.0), (3, 0.42), (5, 0.18), (7, 0.08), (2, 0.05)]
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.07)
        vib = 1 + 0.003 * math.sin(TAU * 4.8 * t) * min(1.0, t / 0.4)
        phase += TAU * f * vib / SR
        breath = 0.96 * breath + 0.04 * rnd.uniform(-1, 1)
        s = 0.0
        for h, g in amps:
            s += g * math.sin(phase * h)
        out[i] = vel * max(0.0, a) * (s + 0.25 * breath)
    return out


def piano(f, dur=1.0, vel=1.0):
    """Piano suave: martillo corto y armónicos que se apagan antes."""
    n = int(dur * SR)
    out = [0.0] * n
    parts = [(1, 1.0, 0.9), (2, 0.45, 0.45), (3, 0.25, 0.25), (4, 0.12, 0.15), (5, 0.06, 0.1)]
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.003)
        out[i] = vel * a * sum(
            g * math.sin(TAU * f * h * 1.0006 ** h * t) * math.exp(-t / d)
            for h, g, d in parts
        )
    return fade_out(out, 0.06)


def guitarron(f, dur=0.7, vel=1.0):
    """Guitarrón de mariachi: cuerda grave pulsada con mucho cuerpo."""
    out = pluck(f, dur, 0.7 * vel, decay=0.994, seed=int(f))
    mix_body = soft_bass(f, dur, 0.6 * vel)
    return [a + b for a, b in zip(out, mix_body)]


def guiro(dur=0.18, vel=1.0, seed=1, rate=55):
    """Güiro: raspado de ruido agudo con los "dientes" del calabazo."""
    rnd = random.Random(seed)
    n = int(dur * SR)
    raw = bandpass([rnd.uniform(-1, 1) for _ in range(n)], 3800, q=1.4)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        env = math.sin(math.pi * i / n) ** 0.7
        teeth = abs(math.sin(math.pi * t * rate)) ** 3
        out[i] = vel * raw[i] * env * (0.3 + 0.7 * teeth)
    return fade_out(out, 0.01)


def conga(f=190, vel=1.0, dur=0.3):
    """Tumbadora: golpe grave con la afinación que baja un poco."""
    n = int(dur * SR)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        phase += TAU * f * (1 + 0.35 * math.exp(-t / 0.02)) / SR
        out[i] = vel * math.sin(phase) * math.exp(-t / 0.11)
    mix(out, 0, noise(0.02, 0.25 * vel, tau=0.005, seed=int(f)))
    return fade_out(out)


def clave(vel=1.0, f=2400):
    """Golpe de madera seco (claves, paila de timbal)."""
    n = int(0.08 * SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        out[i] = vel * (
            math.sin(TAU * f * t) * math.exp(-t / 0.018)
            + 0.4 * math.sin(TAU * f * 1.7 * t) * math.exp(-t / 0.008)
        )
    return fade_out(out, 0.01)


def bell(f, dur=1.0, vel=1.0):
    n = int(dur * SR)
    parts = [(1.0, 1.0, 0.6), (2.0, 0.5, 0.35), (2.76, 0.35, 0.2), (5.4, 0.2, 0.08)]
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        a = min(1.0, t / 0.002)
        out[i] = vel * a * sum(
            g * math.sin(TAU * f * r * t) * math.exp(-t / d) for r, g, d in parts
        )
    return fade_out(out, 0.05)


def noise(dur, vel=1.0, tau=0.1, seed=1, highpass=0.0):
    rnd = random.Random(seed)
    n = int(dur * SR)
    out = [0.0] * n
    prev_in = prev_out = 0.0
    for i in range(n):
        x = rnd.uniform(-1, 1)
        if highpass:
            y = highpass * (prev_out + x - prev_in)
            prev_in, prev_out = x, y
            x = y
        out[i] = vel * x * math.exp(-(i / SR) / tau)
    return fade_out(out)


def tok(vel=1.0):
    """Golpecito de tapa de barro al levantarse."""
    n = int(0.12 * SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        out[i] = vel * (
            0.7 * math.sin(TAU * 820 * t) * math.exp(-t / 0.025)
            + 0.4 * math.sin(TAU * 1340 * t) * math.exp(-t / 0.012)
        )
    mix(out, 0, noise(0.02, 0.5, tau=0.004, seed=9, highpass=0.7))
    return fade_out(out)


def bandpass(buf, freq, q=1.0):
    """Filtro pasa-banda (biquad) centrado en [freq]."""
    w = TAU * freq / SR
    alpha = math.sin(w) / (2 * q)
    b0, b2 = alpha, -alpha
    a0, a1, a2 = 1 + alpha, -2 * math.cos(w), 1 - alpha
    out = [0.0] * len(buf)
    x1 = x2 = y1 = y2 = 0.0
    for i, x in enumerate(buf):
        y = (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x, y1, y
        out[i] = y
    return out


def pencil_stroke(dur, vel=1.0, seed=1, tone=3200):
    """Un trazo de lápiz: ruido áspero en agudos, con el raspado irregular
    del grafito sobre el papel."""
    rnd = random.Random(seed)
    n = int(dur * SR)
    raw = [rnd.uniform(-1, 1) for _ in range(n)]
    hiss = bandpass(raw, tone, q=0.9)
    grain = bandpass([rnd.uniform(-1, 1) for _ in range(n)], 90, q=0.7)
    top = max(1e-9, max(abs(g) for g in grain))
    out = [0.0] * n
    for i in range(n):
        t = i / dur / SR
        env = math.sin(math.pi * t) ** 0.6  # entra y sale
        rough = 0.45 + 0.55 * abs(grain[i]) / top
        out[i] = vel * hiss[i] * env * rough
    return fade_out(out, 0.01)


# --- Procesado --------------------------------------------------------------


def reverb(buf, wet=0.2):
    """Reverberación ligera (filtros peine en paralelo y un pasa-todo)."""
    combs = [(778, 0.72), (808, 0.7), (745, 0.74), (863, 0.68)]
    out = [0.0] * len(buf)
    for delay, fb in combs:
        line = [0.0] * delay
        k = 0
        low = 0.0
        for i, x in enumerate(buf):
            y = line[k]
            low = 0.6 * y + 0.4 * low  # el eco se apaga más en los agudos
            line[k] = x + low * fb
            k = (k + 1) % delay
            out[i] += y
    ap, g = [0.0] * 225, 0.5
    k = 0
    for i, x in enumerate(out):
        d = ap[k]
        y = -g * x + d
        ap[k] = x + g * y
        k = (k + 1) % 225
        out[i] = y
    return [d + wet * w / len(combs) for d, w in zip(buf, out)]


def soft_lowpass(buf, a=0.55):
    out = [0.0] * len(buf)
    y = 0.0
    for i, x in enumerate(buf):
        y += a * (x - y)
        out[i] = y
    return out


# --- Archivos ---------------------------------------------------------------


def normalize(buf, peak):
    top = max(1e-9, max(abs(s) for s in buf))
    return [s * peak / top for s in buf]


def resample_loop(buf, rate):
    """Cambia la frecuencia de muestreo de un ciclo (interpolación lineal que
    da la vuelta al final, para que el ciclo siga sin corte)."""
    n = len(buf)
    m = int(round(n * rate / SR))
    out = [0.0] * m
    for j in range(m):
        x = j * n / m
        i = int(x)
        f = x - i
        out[j] = buf[i] * (1 - f) + buf[(i + 1) % n] * f
    return out


def save(name, buf, peak=0.85, rate=SR):
    buf = normalize(buf, peak)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(
            b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in buf)
        )
    print(f"{name}.wav  {len(buf) / rate:.2f} s")


def save_loop(name, buf, length, peak=0.6):
    """Guarda un ciclo de música que se repite sin corte: lo que suena después
    del final se suma al principio, y la reverberación se calcula sobre dos
    vueltas para que el eco del final siga en el principio."""
    n = int(length * SR)
    loop = buf[:n]
    for i in range(n, len(buf)):
        loop[i % n] += buf[i]
    wet = reverb(soft_lowpass(loop + loop), wet=0.28)
    out = resample_loop(wet[n:], MUSIC_SR)
    assert len(out) * 2 <= MUSIC_MAX_BYTES, f"{name}: no cabe en SoundPool"
    save(name, out, peak, rate=MUSIC_SR)


# --- Efectos ----------------------------------------------------------------


def sfx_ingredients():
    # El número de notas es el valor del ingrediente: 1, 2 o 3.
    b = silence(0.7)
    mix(b, 0, tok(0.8))
    mix(b, 0.03, marimba(midi(64), 0.6))
    save("frijol", b)

    b = silence(0.8)
    mix(b, 0, tok(0.8))
    mix(b, 0.03, marimba(midi(67), 0.5))
    mix(b, 0.13, marimba(midi(72), 0.6))
    save("elote", b)

    b = silence(1.1)
    mix(b, 0, tok(0.8))
    for k, m in enumerate([72, 76, 79]):
        mix(b, 0.03 + k * 0.09, marimba(midi(m), 0.6))
    mix(b, 0.3, bell(midi(96), 0.8, 0.35))
    mix(b, 0.36, bell(midi(103), 0.7, 0.25))
    save("aguacate", b)


def sfx_chile():
    # Siseo picante y trombón triste: wah, wah, wah, waaah.
    b = silence(2.3)
    mix(b, 0, tok(0.8))
    mix(b, 0.02, noise(0.9, 0.35, tau=0.25, seed=3, highpass=0.9))
    t = 0.12
    for m, d in [(55, 0.3), (54, 0.3), (53, 0.3)]:
        mix(b, t, brass(midi(m), d, 0.8, harmonics=6, bright=0.75))
        t += d + 0.03
    mix(b, t, brass(midi(52), 1.0, 0.85, harmonics=6, vibrato=0.018, bright=0.7))
    save("chile", b)


def sfx_lines():
    # Fila: escalita de marimba que sube y termina en un trémolo.
    b = silence(1.3)
    for k, m in enumerate([72, 74, 76, 79, 81]):
        mix(b, k * 0.055, marimba(midi(m), 0.5, 0.9))
    for k in range(6):
        mix(b, 0.3 + k * 0.05, marimba(midi(84), 0.45, 0.7 - k * 0.08))
    mix(b, 0.32, bell(midi(96), 0.9, 0.3))
    save("fila", b)

    # Columna: rasgueo de guitarra (abajo y arriba) y campanitas.
    b = silence(1.5)
    chord = [55, 59, 62, 67, 71]
    strum(chord, 0.0, b, vel=0.55)
    strum(chord, 0.22, b, vel=0.45, up=True)
    mix(b, 0.42, bell(midi(86), 1.0, 0.45))
    mix(b, 0.52, bell(midi(91), 0.9, 0.35))
    save("columna", b)


def sfx_notes():
    # Abrir el menú de notas: roce de papel y un "tic" suave.
    b = silence(0.3)
    rnd = random.Random(21)
    rustle = bandpass([rnd.uniform(-1, 1) for _ in range(int(0.16 * SR))], 1800, q=0.6)
    for i in range(len(rustle)):
        t = i / len(rustle)
        rustle[i] *= math.sin(math.pi * t) ** 1.5
    mix(b, 0, fade_out(rustle), 0.5)
    mix(b, 0.05, marimba(midi(91), 0.2, 0.35, soft=True))
    save("nota", b, peak=0.7)

    # Elegir una nota: lápiz rayando, dos trazos rápidos de ida y vuelta.
    b = silence(0.42)
    mix(b, 0.0, pencil_stroke(0.13, 1.0, seed=5, tone=3400))
    mix(b, 0.15, pencil_stroke(0.11, 0.85, seed=8, tone=3000))
    mix(b, 0.28, pencil_stroke(0.09, 0.6, seed=13, tone=3600))
    save("lapiz", b, peak=0.75)


def sfx_ui():
    # Botón de menú: golpecito de madera y un "pop" corto de marimba.
    b = silence(0.28)
    mix(b, 0, tok(0.55))
    mix(b, 0.008, marimba(midi(79), 0.2, 0.6, soft=True))
    mix(b, 0.05, marimba(midi(86), 0.16, 0.3, soft=True))
    save("boton", b, peak=0.7)


def sfx_heart():
    # Corazón ganado: arpa que sube rápido, campanitas brillantes y un acorde
    # mayor que se queda sonando (algo bueno pasó).
    b = silence(2.0)
    for k, m in enumerate([60, 64, 67, 72, 76, 79, 84]):
        mix(b, k * 0.045, harp(midi(m), 1.0, 0.45))
    for k, m in enumerate([88, 91, 96]):
        mix(b, 0.3 + k * 0.08, bell(midi(m), 1.1, 0.35))
    for m in [72, 76, 79]:
        mix(b, 0.32, marimba(midi(m), 0.9, 0.5, soft=True))
    mix(b, 0.32, soft_bass(midi(48), 1.2, 0.5))
    save("corazon", reverb(b, 0.25), peak=0.8)


def sfx_win():
    # Fanfarria de trompeta (la segunda, una tercera abajo) con guitarra.
    b = silence(2.2)
    t = 0.0
    for m, second, d in [(67, 64, 0.12), (72, 69, 0.12), (76, 72, 0.12)]:
        mix(b, t, brass(midi(m), d + 0.02, 0.7))
        mix(b, t, brass(midi(second), d + 0.02, 0.35))
        t += d
    mix(b, t, brass(midi(79), 0.9, 0.85, vibrato=0.01))
    mix(b, t, brass(midi(76), 0.9, 0.45, vibrato=0.01))
    strum([48, 55, 60, 64, 67], t, b, vel=0.5)
    strum([48, 55, 60, 64, 67], t + 0.3, b, vel=0.4, up=True)
    save("nivel", b)


# --- Música de fondo (suave y ligera) ---------------------------------------


def melody_line(buf, notes, unit, voice, start=0.0):
    t = start
    for m, units in notes:
        if m is not None:
            voice(buf, t, m, units * unit)
        t += units * unit
    return t


def music_vals():
    """Vals de la cocina: 16 compases de 3/4. Bajo en el 1, arpa en el 2 y el
    3, melodía en marimba suave (las notas largas, con trémolo)."""
    beat = 60 / 108
    length = 16 * 3 * beat
    b = silence(length + 3)
    # El último compás es G7 (pide volver a Do): el ciclo no se siente final.
    chords = ["C", "C", "G", "G7", "G7", "G7", "C", "C",
              "C", "C7", "F", "F", "C", "G7", "C", "G7"]
    bass = {"C": (48, 43), "G": (43, 50), "G7": (43, 50), "C7": (48, 43), "F": (41, 48)}
    voicing = {"C": [64, 67, 72], "G": [62, 67, 71], "G7": [62, 65, 71],
               "C7": [64, 70, 72], "F": [65, 69, 72]}
    for bar, ch in enumerate(chords):
        t0 = bar * 3 * beat
        root, fifth = bass[ch]
        mix(b, t0, soft_bass(midi(root if bar % 2 == 0 else fifth), 1.2, 0.5))
        for k in (1, 2):
            for j, m in enumerate(voicing[ch]):
                mix(b, t0 + k * beat + j * 0.012, harp(midi(m), 0.9, 0.16))

    def voice(buf, t, m, dur):
        if dur <= beat * 1.01:
            mix(buf, t, marimba(midi(m), 0.8, 0.5, soft=True))
        else:
            hits = int(dur / 0.11)
            for k in range(hits):
                mix(buf, t + k * 0.11, marimba(midi(m), 0.35, 0.38 if k else 0.5, soft=True))

    melody = [
        (76, 1), (79, 1), (79, 1), (81, 1), (79, 1), (76, 1),
        (74, 1), (77, 1), (77, 1), (79, 1), (77, 1), (74, 1),
        (71, 1), (74, 1), (77, 1), (77, 1), (76, 1), (74, 1),
        (72, 1), (76, 1), (79, 1), (84, 3),
        (79, 1), (76, 1), (72, 1), (70, 1), (72, 1), (76, 1),
        (77, 1), (81, 1), (81, 1), (84, 1), (81, 1), (77, 1),
        (76, 1), (79, 1), (76, 1), (74, 1), (77, 1), (71, 1),
        # Vuelta: Do, y luego Si-Re-Re que suben al Mi del primer compás.
        (76, 1), (74, 1), (72, 1), (71, 1), (74, 1), (74, 1),
    ]
    end = melody_line(b, melody, beat, voice)
    assert abs(end - length) < 1e-6
    save_loop("musica_vals", b, length)


def music_son():
    """Son de la tarde: 16 compases de 6/8 en Sol. Arpa en arpegios, bajo en
    el 1 y el 4, melodía en flauta."""
    eighth = 0.2
    length = 16 * 6 * eighth
    b = silence(length + 3)
    # El último compás es D7 (pide volver a Sol).
    chords = ["G", "G", "C", "D", "G", "G", "D", "G",
              "Em", "C", "D", "G", "C", "D", "G", "D7"]
    tones = {"G": (43, [55, 59, 62, 67]), "C": (48, [55, 60, 64, 67]),
             "D": (50, [57, 62, 66, 69]), "D7": (50, [57, 60, 66, 69]),
             "Em": (40, [55, 59, 64, 67])}
    pattern = [0, 1, 2, 3, 2, 1]
    for bar, ch in enumerate(chords):
        t0 = bar * 6 * eighth
        root, arp = tones[ch]
        mix(b, t0, soft_bass(midi(root), 1.0, 0.45))
        mix(b, t0 + 3 * eighth, soft_bass(midi(root + 7), 0.8, 0.3))
        for k, idx in enumerate(pattern):
            mix(b, t0 + k * eighth, harp(midi(arp[idx]), 0.8, 0.2 if k else 0.26))

    def voice(buf, t, m, dur):
        mix(buf, t, flute(midi(m), dur * 0.95, 0.3))

    melody = [
        (71, 3), (74, 3), (79, 2), (78, 1), (76, 3), (76, 3), (79, 3),
        (78, 2), (76, 1), (74, 3), (71, 3), (74, 3), (79, 3), (83, 3),
        (81, 2), (79, 1), (78, 3), (79, 6),
        (79, 3), (76, 3), (76, 2), (74, 1), (72, 3), (74, 3), (78, 3),
        (79, 2), (81, 1), (83, 3), (84, 3), (81, 3), (81, 2), (79, 1),
        (78, 3), (79, 3), (74, 3),
        # Vuelta: Fa#-Mi-Do-La que bajan al Si del primer compás.
        (78, 2), (76, 1), (72, 2), (69, 1),
    ]
    end = melody_line(b, melody, eighth, voice)
    assert abs(end - length) < 1e-6, (end, length)
    save_loop("musica_son", b, length)


def music_bolero():
    """Bolero de sobremesa: 8 compases de 4/4 en La menor, lento. Guitarra
    suave con el ritmo de bolero, bajo en el 1 y el 3, melodía en flauta."""
    beat = 0.75
    length = 8 * 4 * beat
    b = silence(length + 3)
    # El último compás es E7 (pide volver a La menor).
    chords = ["Am", "Dm", "E7", "Am", "F", "Dm", "Am", "E7"]
    voicing = {"Am": [57, 60, 64], "Dm": [57, 62, 65], "E7": [56, 59, 62, 64],
               "F": [57, 60, 65]}
    bass = {"Am": (45, 40), "Dm": (50, 45), "E7": (40, 47), "F": (41, 48)}
    # Ritmo de bolero: negra, dos corcheas, negra, negra.
    hits = [(0, 0.2), (1, 0.13), (1.5, 0.13), (2, 0.17), (3, 0.13)]
    for bar, ch in enumerate(chords):
        t0 = bar * 4 * beat
        root, fifth = bass[ch]
        mix(b, t0, soft_bass(midi(root), 1.3, 0.5))
        mix(b, t0 + 2 * beat, soft_bass(midi(fifth), 1.2, 0.38))
        for at, vel in hits:
            for j, m in enumerate(voicing[ch]):
                mix(b, t0 + at * beat + j * 0.016, harp(midi(m), 0.7, vel))

    def voice(buf, t, m, dur):
        mix(buf, t, flute(midi(m), dur * 0.97, 0.32))

    melody = [
        (76, 2), (77, 1), (76, 1), (74, 3), (72, 1),
        (71, 2), (74, 1), (71, 1), (72, 4),
        (72, 2), (77, 1), (76, 1), (74, 2), (77, 1), (74, 1),
        # Vuelta: Do-Si-La y Sol#-Si-Re que suben al Mi del primer compás.
        (72, 2), (71, 1), (69, 1), (68, 2), (71, 1), (74, 1),
    ]
    end = melody_line(b, melody, beat, voice)
    assert abs(end - length) < 1e-6
    save_loop("musica_bolero", b, length)


def third_below(m, scale):
    """La nota una tercera abajo dentro de la escala [scale] (clases de
    altura); fuera de la escala, tres semitonos abajo."""
    if m % 12 not in scale:
        return m - 3
    for d in range(1, 6):
        if (m - d) % 12 in scale:
            first = m - d
            break
    for d in range(1, 6):
        if (first - d) % 12 in scale:
            return first - d
    return m - 3


def music_mariachi():
    """Serenata de mariachi: son jalisciense de 16 compases en Re, con la
    sesquiáltera (un compás en 6/8 y otro en 3/4). Violines en terceras,
    trompetas que contestan, vihuela rasgueada y guitarrón."""
    eighth = 0.19
    length = 16 * 6 * eighth
    b = silence(length + 3)
    scale = {2, 4, 6, 7, 9, 11, 1}  # Re mayor
    # El último compás es A7 (pide volver a Re).
    chords = ["D", "D", "A7", "A7", "A7", "A7", "D", "D",
              "G", "G", "D", "D", "A7", "A7", "D", "A7"]
    vihuela = {"D": [62, 66, 69, 74], "G": [62, 67, 71, 74], "A7": [61, 64, 67, 69]}
    bass = {"D": (38, 45), "G": (43, 38), "A7": (45, 40)}
    for bar, ch in enumerate(chords):
        t0 = bar * 6 * eighth
        root, fifth = bass[ch]
        if bar % 2 == 0:
            # 6/8: dos tiempos (1 y 4).
            mix(b, t0, guitarron(midi(root), 0.6, 0.55))
            mix(b, t0 + 3 * eighth, guitarron(midi(fifth), 0.5, 0.45))
            hits = [(0, 0.2, False), (2, 0.12, True), (3, 0.17, False), (5, 0.12, True)]
        else:
            # 3/4: tres tiempos (1, 3 y 5).
            for k, m in enumerate([root, fifth, root]):
                mix(b, t0 + 2 * k * eighth, guitarron(midi(m), 0.4, 0.5 if k == 0 else 0.4))
            hits = [(0, 0.2, False), (2, 0.16, False), (4, 0.16, False), (5, 0.1, True)]
        for at, vel, up in hits:
            strum(vihuela[ch], t0 + at * eighth, b, gap=0.007, dur=0.3,
                  vel=vel, decay=0.99, up=up)

    def violins(buf, t, m, dur):
        mix(buf, t, violin(midi(m), dur * 0.92, 0.3))
        mix(buf, t, violin(midi(third_below(m, scale)), dur * 0.92, 0.2))

    melody = [
        (69, 2), (74, 1), (78, 2), (76, 1), (74, 3), (69, 3),
        (73, 2), (76, 1), (79, 2), (78, 1), (76, 3), (73, 3),
        (69, 1), (73, 1), (76, 1), (79, 2), (78, 1), (76, 2), (74, 1), (73, 3),
        (74, 2), (78, 1), (81, 2), (78, 1), (74, 6),
        (71, 2), (74, 1), (79, 2), (78, 1), (76, 2), (74, 1), (71, 3),
        (69, 2), (74, 1), (78, 2), (76, 1), (74, 3), (78, 3),
        (76, 2), (79, 1), (76, 2), (73, 1), (69, 3), (73, 3),
        (74, 6),
        # Vuelta: Mi-Do#-Si-Do# que bajan al La del primer compás.
        (76, 2), (73, 1), (71, 2), (73, 1),
    ]
    end = melody_line(b, melody, eighth, violins)
    assert abs(end - length) < 1e-6, (end, length)

    def trumpets(buf, t, m, dur):
        mix(buf, t, brass(midi(m), dur * 0.9, 0.28, harmonics=7, vibrato=0.006, bright=0.68))
        mix(buf, t, brass(midi(third_below(m, scale)), dur * 0.9, 0.18,
                          harmonics=7, vibrato=0.006, bright=0.68))

    # Las trompetas contestan cuando los violines sostienen una nota.
    melody_line(b, [(None, 3), (74, 1), (76, 1), (78, 1), (79, 2)], eighth,
                trumpets, start=7 * 6 * eighth)
    melody_line(b, [(None, 3), (81, 1), (78, 1), (74, 1), (76, 3)], eighth,
                trumpets, start=14 * 6 * eighth)
    save_loop("musica_mariachi", b, length)


def music_cumbia():
    """Cumbia del mercado: 12 compases de 4/4 en La menor. Acordeón en la
    melodía y en los contratiempos, güiro, tumbadora y bajo."""
    eighth = 0.3
    length = 12 * 8 * eighth
    b = silence(length + 3)
    # El último compás es E7 (pide volver a La menor).
    chords = ["Am", "Am", "Dm", "Dm", "G", "G", "C", "C", "F", "Dm", "E7", "E7"]
    voicing = {"Am": [57, 60, 64], "Dm": [57, 62, 65], "G": [55, 59, 62],
               "C": [55, 60, 64], "F": [57, 60, 65], "E7": [56, 59, 62, 64]}
    bass = {"Am": (45, 40), "Dm": (50, 45), "G": (43, 50), "C": (48, 43),
            "F": (41, 48), "E7": (40, 47)}
    for bar, ch in enumerate(chords):
        t0 = bar * 8 * eighth
        root, fifth = bass[ch]
        for at, m, d, v in [(0, root, 0.75, 0.55), (3, fifth, 0.3, 0.4),
                            (4, root, 0.55, 0.5), (6, fifth, 0.5, 0.4)]:
            mix(b, t0 + at * eighth, soft_bass(midi(m), d, v))
            mix(b, t0 + at * eighth, pluck(midi(m), d, 0.15 * v, decay=0.993))
        # Acordeón en los contratiempos, corto.
        for k in (1, 3, 5, 7):
            for m in voicing[ch]:
                mix(b, t0 + k * eighth, reed(midi(m), 0.13, 0.07))
        # Güiro: largo en el tiempo y dos cortitos ("chi-ki-chi").
        for beat in range(4):
            tb = t0 + beat * 2 * eighth
            mix(b, tb, guiro(0.24, 0.22, seed=bar * 4 + beat))
            mix(b, tb + eighth, guiro(0.07, 0.14, seed=99 + beat, rate=70))
            mix(b, tb + 1.5 * eighth, guiro(0.07, 0.14, seed=199 + beat, rate=70))
        # Tumbadora al final del compás.
        mix(b, t0 + 6 * eighth, conga(240, 0.3))
        mix(b, t0 + 7 * eighth, conga(185, 0.38))

    def voice(buf, t, m, dur):
        mix(buf, t, reed(midi(m), dur * 0.88, 0.26))

    melody = [
        (76, 1), (74, 1), (72, 2), (71, 1), (72, 1), (69, 2),
        (None, 2), (69, 1), (71, 1), (72, 1), (74, 1), (76, 2),
        (77, 1), (76, 1), (74, 2), (72, 1), (74, 1), (77, 2),
        (76, 3), (74, 1), (72, 4),
        (71, 1), (72, 1), (74, 2), (71, 1), (74, 1), (79, 2),
        (77, 2), (76, 1), (74, 1), (71, 4),
        (72, 1), (74, 1), (76, 2), (72, 1), (76, 1), (79, 2),
        (76, 2), (74, 1), (72, 1), (76, 4),
        (77, 2), (76, 1), (77, 1), (81, 2), (77, 2),
        (74, 2), (77, 1), (76, 1), (74, 2), (72, 2),
        (71, 2), (68, 1), (71, 1), (74, 2), (71, 2),
        # Vuelta: Sol#-Si-Re y Si-Re-Re# que suben al Mi del primer compás.
        (68, 2), (71, 1), (74, 1), (None, 1), (71, 1), (74, 1), (75, 1),
    ]
    end = melody_line(b, melody, eighth, voice)
    assert abs(end - length) < 1e-6, (end, length)
    save_loop("musica_cumbia", b, length)


def music_danzon():
    """Danzón del portal: 16 compases de 2/4 en Fa, como en los portales de
    Veracruz. Clarinete, piano, bajo, güiro y el cinquillo en la paila."""
    sixteenth = 0.16
    length = 16 * 8 * sixteenth
    b = silence(length + 3)
    # El último compás es C7 (pide volver a Fa).
    chords = ["F", "F", "C7", "C7", "C7", "C7", "F", "F",
              "Bb", "Bb", "F", "F", "C7", "C7", "F", "C7"]
    voicing = {"F": [65, 69, 72], "C7": [64, 67, 70, 72], "Bb": [65, 70, 74]}
    bass = {"F": (41, 48), "C7": (48, 43), "Bb": (46, 41)}
    cinquillo = [0, 2, 3, 5, 6]
    for bar, ch in enumerate(chords):
        t0 = bar * 8 * sixteenth
        root, fifth = bass[ch]
        mix(b, t0, soft_bass(midi(root), 0.6, 0.5))
        mix(b, t0 + 4 * sixteenth, soft_bass(midi(fifth), 0.5, 0.4))
        for k, v in [(2, 0.13), (6, 0.11)]:
            for j, m in enumerate(voicing[ch]):
                mix(b, t0 + k * sixteenth + j * 0.006, piano(midi(m), 0.45, v))
        # La paila: cinquillo en un compás y tiempos parejos en el otro.
        for k in (cinquillo if bar % 2 == 0 else [0, 2, 4, 6]):
            mix(b, t0 + k * sixteenth, clave(0.16 if k else 0.22, f=1700))
        for k in (0, 4):
            mix(b, t0 + k * sixteenth, guiro(0.3, 0.14, seed=bar * 2 + k, rate=45))

    def voice(buf, t, m, dur):
        mix(buf, t, clarinet(midi(m), dur * 0.96, 0.32))

    melody = [
        (72, 3), (69, 1), (72, 2), (77, 2),
        (76, 2), (74, 2), (72, 4),
        (70, 3), (72, 1), (76, 2), (79, 2),
        (77, 2), (76, 2), (74, 4),
        (72, 3), (70, 1), (67, 2), (70, 2),
        (74, 2), (72, 2), (70, 2), (69, 2),
        (69, 3), (72, 1), (77, 2), (81, 2),
        (77, 6), (None, 2),
        (74, 3), (77, 1), (74, 2), (70, 2),
        (74, 2), (77, 2), (82, 4),
        (81, 3), (79, 1), (77, 2), (72, 2),
        (76, 2), (77, 2), (81, 4),
        (79, 3), (76, 1), (72, 2), (70, 2),
        (76, 2), (74, 2), (72, 4),
        (69, 3), (72, 1), (77, 4),
        # Vuelta: Mi-Re-Sib y Si natural que sube al Do del primer compás.
        (76, 2), (74, 2), (70, 2), (71, 2),
    ]
    end = melody_line(b, melody, sixteenth, voice)
    assert abs(end - length) < 1e-6, (end, length)
    save_loop("musica_danzon", b, length)


JOBS = {
    "ingredientes": sfx_ingredients,
    "chile": sfx_chile,
    "lineas": sfx_lines,
    "nivel": sfx_win,
    "notas": sfx_notes,
    "ui": sfx_ui,
    "corazon": sfx_heart,
    "vals": music_vals,
    "son": music_son,
    "bolero": music_bolero,
    "mariachi": music_mariachi,
    "cumbia": music_cumbia,
    "danzon": music_danzon,
}


if __name__ == "__main__":
    import sys

    for job in sys.argv[1:] or list(JOBS):
        JOBS[job]()
