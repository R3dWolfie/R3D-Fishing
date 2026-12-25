#!/usr/bin/env python3
"""make_words.py cmudict.dict: teaches the singers to read English. Writes to assets/sing
  rules.txt  how a letter sounds between its neighbours, learnt from the list
  words.gz   every word of the list those rules get wrong, sorted
The list is the CMU Pronouncing Dictionary, its terms are in assets/sing/CMUDICT.txt.
Takes about two minutes."""
import collections, gzip, math, os, random, re, sys

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/sing")
SOUNDS = "AA AE AH AO AW AY B CH D DH EH ER EY F G HH IH IY JH K L M N NG OW OY P R S SH T TH UH UW V W Y Z ZH".split()
CODE = {s: "aA@owybCdDeEFfghiIjklmnNOJprsStTuUvWYzZ"[i] for i, s in enumerate(SOUNDS)}
# Neighbours looked at, letters before and after: the shortest that settles it wins.
CONTEXTS = [(0, 0), (0, 1), (1, 0), (1, 1), (0, 2), (1, 2), (2, 1), (0, 3), (2, 2), (1, 3), (3, 1), (2, 3), (3, 2), (3, 3), (1, 4), (2, 4), (4, 2)]
PAD = "#####"


def read(path):
    words = {}
    for line in open(path, encoding="utf-8", errors="ignore"):
        word, *sounds = line.split() or [""]
        if re.fullmatch(r"[a-z']+", word) and word not in words:
            words[word] = [s.rstrip("012") for s in sounds]
    return words


def line_up(word, sounds, odds):
    """Which sounds belong to which letter: none, one or two each."""
    n, m = len(word), len(sounds)
    best = [[-1e9] * (m + 1) for _ in range(n + 1)]
    came = [[0] * (m + 1) for _ in range(n + 1)]
    best[0][0] = 0
    for i in range(n):
        for j in range(m + 1):
            if best[i][j] <= -1e8:
                continue
            for k in (0, 1, 2):
                if j + k > m:
                    break
                score = best[i][j] + math.log(odds[word[i], tuple(sounds[j:j + k])]) - (1.5 if k == 2 else 0)
                if score > best[i + 1][j + k]:
                    best[i + 1][j + k] = score
                    came[i + 1][j + k] = k
    if best[n][m] <= -1e8:
        return None
    out, j = [], m
    for i in range(n, 0, -1):
        k = came[i][j]
        out.append(tuple(sounds[j - k:j]))
        j -= k
    return out[::-1]


def shares(counts):
    total = collections.defaultdict(float)
    for (letter, _), v in counts.items():
        total[letter] += v
    return collections.defaultdict(lambda: 1e-7, {k: v / total[k[0]] for k, v in counts.items()})


def key(padded, i, before, after):
    return padded[i - before:i] + "<" + padded[i] + ">" + padded[i + 1:i + 1 + after]


def learn(words, least=4):
    some = [w for w in words if "'" not in w and len(w) > 1]
    random.Random(4).shuffle(some)
    counts = collections.defaultdict(lambda: 1e-3)
    for w in some[:40000]:
        sounds = words[w]
        for i, letter in enumerate(w):
            middle = i * len(sounds) // len(w)
            for q in (middle - 1, middle, middle + 1):
                if 0 <= q < len(sounds):
                    counts[letter, (sounds[q],)] += 1
    odds = shares(counts)
    for letter in "abcdefghijklmnopqrstuvwxyz":
        odds[letter, ()] = 0.1
    for _ in range(5):
        counts = collections.defaultdict(float)
        for w in some[:40000]:
            for pair in zip(w, line_up(w, words[w], odds) or []):
                counts[pair] += 1
        odds = shares(counts)
    lined = [(PAD + w + PAD, a) for w in some for a in [line_up(w, words[w], odds)] if a]
    rules = {}
    for q, (before, after) in enumerate(CONTEXTS):
        seen = collections.defaultdict(collections.Counter)
        right = collections.Counter()
        for padded, a in lined:
            for i, sound in enumerate(a):
                k = key(padded, i + 5, before, after)
                seen[k][sound] += 1
                if q and guess(rules, padded, i + 5, q - 1) == sound:
                    right[k] += 1
        new = {}
        for k, c in seen.items():
            sound, n = c.most_common(1)[0]
            if q == 0 or n - right[k] >= least:
                new[k] = sound
        rules.update(new)
    return rules


def guess(rules, padded, i, upto=len(CONTEXTS) - 1):
    for q in range(upto, -1, -1):
        k = key(padded, i, *CONTEXTS[q])
        if k in rules:
            return rules[k]
    return ()


def say(rules, word):
    padded = PAD + word + PAD
    return [s for i in range(5, 5 + len(word)) for s in guess(rules, padded, i)]


def main():
    words = read(sys.argv[1])
    rules = learn(words)
    os.makedirs(OUT, exist_ok=True)
    pack = lambda sounds: "".join(CODE[s] for s in sounds)
    with open(OUT + "/rules.txt", "w") as f:
        f.writelines("%s %s\n" % (k, pack(v)) for k, v in sorted(rules.items()))
    wrong = sorted((w, pack(s)) for w, s in words.items() if say(rules, w) != s)
    data = "".join("%s %s\n" % row for row in wrong).encode()
    with open(OUT + "/words.gz", "wb") as f:
        f.write(gzip.compress(data, 9, mtime=0))
    print("%d rules, %d of %d words by heart, %d kB" % (len(rules), len(wrong), len(words), os.path.getsize(OUT + "/words.gz") // 1024))


if __name__ == "__main__":
    main()
