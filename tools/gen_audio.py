"""Генерирует все звуки и музыку игры в папку audio/ (WAV, 22050 Гц, моно).
Запуск: python3 tools/gen_audio.py  (нужен numpy). Всё синтезируется кодом — без чужих файлов."""
import os, wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")
rng = np.random.default_rng(7)


def save(name, x, gain=0.9):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * gain
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(data.tobytes())


def t(sec):
    return np.arange(int(sec * SR)) / SR


def lowpass(x, a):
    y = np.zeros_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc); y[i] = acc
    return y


def env(n, attack=0.005, release=None, curve=4.0):
    e = np.ones(n)
    a = max(1, int(attack * SR)); e[:a] = np.linspace(0, 1, a)
    if release is None:
        e *= np.exp(-curve * np.linspace(0, 1, n))
    return e


def noise(sec):
    return rng.uniform(-1, 1, int(sec * SR))


def saw(f, tt):
    return 2 * ((f * tt) % 1.0) - 1


def sq(f, tt, duty=0.5):
    return np.where((f * tt) % 1.0 < duty, 1.0, -1.0)


# --- Эффекты -----------------------------------------------------------
def make_sfx():
    tt = t(1.0)
    # Винтовой мотор: гул + «тарахтение» лопастей; ровно 1 с, чтобы зацикливался без щелчка
    base = saw(55, tt) * 0.5 + saw(110, tt) * 0.3 + np.sin(2 * np.pi * 220 * tt) * 0.1
    am = 0.6 + 0.4 * np.sin(2 * np.pi * 25 * tt)
    save("engine_prop", lowpass(base * am + noise(1.0) * 0.15, 0.25), 0.7)
    # Реактивный: шум-рёв со свистом
    roar = lowpass(noise(1.0), 0.08) * 2.5 + np.sin(2 * np.pi * 1760 * tt) * 0.04
    save("engine_jet", roar, 0.7)
    # Пулемёт
    n = int(0.09 * SR); x = noise(0.09) * np.exp(-np.linspace(0, 6, n))
    x += np.sin(2 * np.pi * 90 * t(0.09)) * np.exp(-np.linspace(0, 8, n)) * 1.5
    save("gun", lowpass(x, 0.5), 0.8)
    # Автопушка
    n = int(0.2 * SR); x = noise(0.2) * np.exp(-np.linspace(0, 5, n))
    x += np.sin(2 * np.pi * 60 * t(0.2)) * np.exp(-np.linspace(0, 6, n)) * 2
    save("cannon", lowpass(x, 0.3), 0.9)
    # Ракета: нарастающий шипящий свист
    n = int(0.9 * SR); x = lowpass(noise(0.9), 0.25) * np.concatenate([np.linspace(0, 1, n // 6), np.exp(-np.linspace(0, 2.5, n - n // 6))])
    save("rocket", x, 0.8)
    # Взрыв
    n = int(1.8 * SR); x = lowpass(noise(1.8), 0.06) * np.exp(-np.linspace(0, 4, n)) * 3
    x += np.sin(2 * np.pi * 40 * t(1.8) * (1 - 0.4 * np.linspace(0, 1, n))) * np.exp(-np.linspace(0, 5, n)) * 1.5
    x += noise(1.8) * np.exp(-np.linspace(0, 25, n)) * 0.6
    save("explosion", x, 0.95)
    # Попадание по врагу (звонкий «тинь»)
    tt2 = t(0.12); x = (np.sin(2 * np.pi * 1300 * tt2) + 0.5 * np.sin(2 * np.pi * 2100 * tt2)) * np.exp(-np.linspace(0, 7, len(tt2)))
    save("hit", x, 0.5)
    # Попадание по нам (глухой удар)
    tt2 = t(0.18); x = np.sin(2 * np.pi * 120 * tt2) * np.exp(-np.linspace(0, 8, len(tt2))) + lowpass(noise(0.18), 0.2) * np.exp(-np.linspace(0, 10, len(tt2)))
    save("hurt", x, 0.8)
    # Захват цели: два бипа
    tt2 = t(0.07)
    b = sq(1400, tt2, 0.5) * 0.4
    save("lock", np.concatenate([b, np.zeros(int(0.04 * SR)), sq(1800, tt2) * 0.4]), 0.4)
    # Перезарядка: клац-клац
    def clack(f):
        tt3 = t(0.05); return (noise(0.05) * 0.6 + np.sin(2 * np.pi * f * tt3)) * np.exp(-np.linspace(0, 10, len(tt3)))
    save("reload", np.concatenate([clack(900), np.zeros(int(0.12 * SR)), clack(700)]), 0.6)
    # Клик интерфейса
    tt2 = t(0.04); save("click", np.sin(2 * np.pi * 900 * tt2) * np.exp(-np.linspace(0, 9, len(tt2))), 0.4)
    # Покупка: звон монет (арпеджио)
    parts = []
    for f in (988, 1319, 1568, 1976):
        tt2 = t(0.09); parts.append((np.sin(2 * np.pi * f * tt2) + 0.3 * np.sin(2 * np.pi * f * 2 * tt2)) * np.exp(-np.linspace(0, 4, len(tt2))))
    save("buy", np.concatenate(parts), 0.5)
    # Ошибка
    tt2 = t(0.25); save("error", sq(160, tt2) * np.exp(-np.linspace(0, 3, len(tt2))), 0.35)
    # Шаг
    tt2 = t(0.07); save("step", lowpass(noise(0.07), 0.15) * np.exp(-np.linspace(0, 9, len(tt2))), 0.5)
    # Писк тревоги (батарея)
    tt2 = t(0.15); save("alarm", sq(880, tt2) * 0.5, 0.3)
    # Свист падения
    tt2 = t(2.5); f = 900 - 600 * (tt2 / 2.5)
    save("falling", np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.5 + lowpass(noise(2.5), 0.1), 0.5)
    # «Суперудар» — эффектный удар
    tt2 = t(1.2); x = np.sin(2 * np.pi * np.cumsum(200 - 150 * tt2 / 1.2) / SR) * np.exp(-np.linspace(0, 3, len(tt2)))
    x += lowpass(noise(1.2), 0.05) * np.exp(-np.linspace(0, 4, len(tt2))) * 2
    save("slowmo", x, 0.9)
    # Голоса-бубнилки для NPC: короткие слоги с формантами
    vowels = [(730, 1090), (530, 1840), (270, 2290), (570, 840), (300, 870)]
    for i, (f1, f2) in enumerate(vowels):
        tt2 = t(0.09)
        src = saw(140, tt2)
        x = src * (np.sin(2 * np.pi * f1 * tt2) * 0.8 + np.sin(2 * np.pi * f2 * tt2) * 0.4)
        x *= np.sin(np.pi * np.linspace(0, 1, len(tt2))) ** 0.7
        save("voice_%d" % i, lowpass(x, 0.35), 0.5)


# --- Музыка ------------------------------------------------------------
NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def freq(name, octave):
    return 440.0 * 2 ** ((NOTE[name] + (octave - 4) * 12 - 9) / 12)


def chord_freqs(root, octave, minor):
    r = freq(root, octave)
    third = 2 ** ((3 if minor else 4) / 12)
    return [r, r * third, r * 2 ** (7 / 12)]


def kick(n):
    tt2 = np.arange(n) / SR
    f = 120 * np.exp(-tt2 * 30) + 45
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt2 * 9)


def snare(n):
    tt2 = np.arange(n) / SR
    return (rng.uniform(-1, 1, n) * 0.7 + np.sin(2 * np.pi * 190 * tt2) * 0.4) * np.exp(-tt2 * 18)


def hat(n):
    tt2 = np.arange(n) / SR
    x = rng.uniform(-1, 1, n)
    return (x - lowpass(x, 0.3)) * np.exp(-tt2 * 60)


def render_song(bpm, prog, bars_per_chord, style):
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars_per_chord * len(prog)
    n = int(total * SR)
    out = np.zeros(n)

    def add(x, start):
        s = int(start * SR)
        e = min(n, s + len(x))
        if s < n:
            out[s:e] += x[: e - s]

    for ci, (root, minor) in enumerate(prog):
        c0 = ci * bars_per_chord * bar
        dur = bars_per_chord * bar
        ch = chord_freqs(root, 3, minor)
        tt2 = np.arange(int(dur * SR)) / SR
        # Пэд-аккорд
        pad = sum(np.sin(2 * np.pi * f * tt2) + 0.3 * np.sin(2 * np.pi * f * 2.005 * tt2) for f in ch)
        pad *= np.minimum(1, np.minimum(tt2 / 0.3, (dur - tt2) / 0.3))
        add(pad * (0.12 if style == "calm" else 0.08), c0)
        steps = int(bars_per_chord * 8)
        for s in range(steps):
            st = c0 + s * beat / 2
            # Бас
            if style == "calm":
                if s % 4 == 0:
                    tt3 = t(beat * 1.8); f = ch[0] / 2
                    add(np.sin(2 * np.pi * f * tt3) * np.exp(-tt3 * 2) * 0.5, st)
            else:
                tt3 = t(beat / 2 * 0.9); f = ch[0] / 2 * (2 if s % 4 == 3 else 1)
                add(lowpass(saw(f, tt3), 0.2) * np.exp(-tt3 * 4) * 0.45, st)
            # Мелодия-арпеджио
            if style == "calm":
                if s % 2 == 0:
                    f = ch[(s // 2) % 3] * 2
                    tt3 = t(beat * 0.9)
                    add((np.sin(2 * np.pi * f * tt3) + 0.2 * np.sin(2 * np.pi * f * 3 * tt3)) * np.exp(-tt3 * 3) * 0.18, st)
            else:
                f = ch[[0, 1, 2, 1, 2, 0, 2, 1][s % 8]] * 4
                tt3 = t(beat / 2 * 0.8)
                add(sq(f, tt3, 0.25) * np.exp(-tt3 * 6) * 0.07, st)
            # Барабаны
            b = s % 8
            if style == "calm":
                if b in (0, 5):
                    add(kick(int(0.3 * SR)) * 0.45, st)
                if b == 4:
                    add(snare(int(0.2 * SR)) * 0.15, st)
                if b % 2 == 1:
                    add(hat(int(0.05 * SR)) * 0.08, st)
            else:
                if b in (0, 3, 4):
                    add(kick(int(0.25 * SR)) * 0.6, st)
                if b in (2, 6):
                    add(snare(int(0.2 * SR)) * 0.35, st)
                add(hat(int(0.04 * SR)) * 0.1, st)
    return lowpass(out, 0.6)


def make_music():
    calm = [("A", True), ("F", False), ("C", False), ("G", False)] * 2
    save("music_hangar", render_song(84, calm, 1, "calm"), 0.6)
    action = [("D", True), ("A#", False), ("F", False), ("C", False), ("D", True), ("A#", False), ("C", False), ("A", False)]
    save("music_flight", render_song(140, action, 1, "action"), 0.6)
    room = [("E", True), ("C", False), ("G", False), ("D", False)] * 2
    save("music_room", render_song(72, room, 1, "calm"), 0.5)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    make_sfx()
    make_music()
    print("ok:", sorted(os.listdir(OUT)))
