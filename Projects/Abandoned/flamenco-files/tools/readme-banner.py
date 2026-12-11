#!/usr/bin/env python3
"""Draw the README banners (docs/assets/banner-{dark,light}.svg) in Flamenco
Shell's banner style: title, chips, and a vector sketch of the Files window."""
from pathlib import Path

root = Path(__file__).resolve().parent.parent
FONT = "'Google Sans Flex', 'Google Sans', Inter, Roboto, 'Segoe UI', 'Helvetica Neue', Arial, sans-serif"

THEMES = {
    "dark": dict(bg="#140f10", surface="#1d1617", high="#281e20", highest="#34272a", border="#46343a",
                 text="#f5e9e7", dim="#b9a3a2", accent="#ff5d73", on="#2a0910", accent2="#ffb867", accent3="#e98aa8",
                 back="#a3394b", blob=0.38, shadow=0.35),
    "light": dict(bg="#fbf3f1", surface="#ffffff", high="#f4e8e5", highest="#ebdad6", border="#ddc6c2",
                  text="#2b1b1c", dim="#7b6564", accent="#d0304d", on="#ffffff", accent2="#b8740f", accent3="#a8456a",
                  back="#e58a9a", blob=0.22, shadow=0.12),
}


def folder(x, y, w, c, back, sel=False):
    h = w * 0.8
    r = w * 0.13
    out = [
        f'<rect x="{x:.1f}" y="{y:.1f}" width="{w*0.44:.1f}" height="{h*0.3:.1f}" rx="{r*0.8:.1f}" fill="{back}"/>',
        f'<rect x="{x:.1f}" y="{y+h*0.1:.1f}" width="{w:.1f}" height="{h*0.9:.1f}" rx="{r:.1f}" fill="{back}"/>',
        f'<rect x="{x:.1f}" y="{y+h*0.24:.1f}" width="{w:.1f}" height="{h*0.76:.1f}" rx="{r:.1f}" fill="{c}"/>',
    ]
    return "".join(out)


def banner(t):
    p = THEMES[t]
    s = []
    a = s.append
    a(f'<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="440" viewBox="0 0 1280 440" role="img" aria-label="Flamenco Files: a Material 3 Expressive file manager for Flamenco Shell">')
    a('<title>Flamenco Files: a Material 3 Expressive file manager for Flamenco Shell</title>')
    a('<defs>')
    a(f'<linearGradient id="badge" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{p["accent"]}"/><stop offset="1" stop-color="{p["accent2"]}"/></linearGradient>')
    for i, c in enumerate([p["accent"], p["accent2"], p["accent3"]]):
        a(f'<radialGradient id="blob{i}" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{c}" stop-opacity="{p["blob"]}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient>')
    a('<clipPath id="card"><rect width="1280" height="440" rx="32"/></clipPath>')
    a('<clipPath id="win"><rect x="660" y="52" width="568" height="336" rx="22"/></clipPath>')
    a(f'<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="12" stdDeviation="16" flood-color="#000" flood-opacity="{p["shadow"]}"/></filter>')
    a('</defs>')

    # card + blobs
    a('<g clip-path="url(#card)">')
    a(f'<rect width="1280" height="440" fill="{p["bg"]}"/>')
    a('<circle cx="1060" cy="30" r="360" fill="url(#blob0)"/><circle cx="150" cy="440" r="320" fill="url(#blob1)"/><circle cx="600" cy="-40" r="240" fill="url(#blob2)"/>')
    a('</g>')
    a(f'<rect x="0.5" y="0.5" width="1279" height="439" rx="32" fill="none" stroke="{p["border"]}"/>')

    # badge with an open folder
    a('<g transform="translate(64 70)">')
    a('<rect width="92" height="92" rx="26" fill="url(#badge)"/>')
    a(f'<path d="M22 30a6 6 0 0 1 6-6h13l6 6h18a6 6 0 0 1 6 6v4H22z" fill="{p["on"]}" opacity=".55"/>')
    a(f'<path d="M20 42a6 6 0 0 1 6-6h44a6 6 0 0 1 6 6v20a6 6 0 0 1-6 6H26a6 6 0 0 1-6-6z" fill="{p["on"]}"/>')
    a('</g>')

    a(f'<text x="64" y="236" font-family="{FONT}" font-size="64" font-weight="800" fill="{p["text"]}" letter-spacing="-1.5">Flamenco Files</text>')
    a(f'<text x="66" y="276" font-family="{FONT}" font-size="22" fill="{p["dim"]}">A Material 3 Expressive file manager that</text>')
    a(f'<text x="66" y="306" font-family="{FONT}" font-size="22" fill="{p["dim"]}">follows Flamenco Shell’s theme, live.</text>')

    # chips
    x = 64
    for i, label in enumerate(["Qt 6", "niri", "Hyprland", "KDE", "GNOME"]):
        w = 22 + len(label) * 8.6
        fill, fg = (p["accent"], p["on"]) if i == 0 else (p["highest"], p["text"])
        a(f'<rect x="{x:.1f}" y="340" width="{w:.1f}" height="34" rx="17" fill="{fill}"/>')
        a(f'<text x="{x + w/2:.1f}" y="362" text-anchor="middle" font-family="{FONT}" font-size="14" font-weight="600" fill="{fg}">{label}</text>')
        x += w + 9

    # ── the window sketch ──
    a('<g filter="url(#soft)">')
    a(f'<rect x="660" y="52" width="568" height="336" rx="22" fill="{p["bg"]}" stroke="{p["border"]}"/>')
    a('</g>')
    a('<g clip-path="url(#win)">')
    # title bar: badge, tabs, window buttons
    a(f'<rect x="676" y="64" width="20" height="20" rx="7" fill="{p["accent"]}"/>')
    a(f'<rect x="703" y="70" width="36" height="8" rx="4" fill="{p["text"]}" opacity=".85"/>')
    a(f'<rect x="806" y="62" width="112" height="24" rx="12" fill="{p["high"]}" stroke="{p["border"]}"/>')
    a(f'<rect x="822" y="70" width="10" height="8" rx="2" fill="{p["accent"]}"/><rect x="838" y="71" width="52" height="6" rx="3" fill="{p["text"]}" opacity=".7"/>')
    a(f'<rect x="926" y="71" width="40" height="6" rx="3" fill="{p["dim"]}" opacity=".6"/>')
    for i, cx in enumerate([1168, 1188, 1208]):
        a(f'<circle cx="{cx}" cy="74" r="5" fill="{p["dim"] if i < 2 else p["accent"]}" opacity="{.6 if i < 2 else .9}"/>')
    # sidebar
    a(f'<rect x="672" y="98" width="62" height="24" rx="10" fill="{p["accent"]}" opacity=".28"/>')
    a(f'<rect x="684" y="107" width="34" height="6" rx="3" fill="{p["text"]}" opacity=".8"/>')
    a(f'<rect x="676" y="136" width="30" height="5" rx="2.5" fill="{p["accent"]}"/>')
    a(f'<rect x="670" y="148" width="124" height="24" rx="12" fill="{p["accent"]}"/>')
    a(f'<rect x="684" y="156" width="8" height="8" rx="2" fill="{p["on"]}"/><rect x="700" y="157" width="44" height="6" rx="3" fill="{p["on"]}"/>')
    for i in range(5):
        y = 182 + i * 24
        a(f'<rect x="684" y="{y+3}" width="8" height="8" rx="2" fill="{p["dim"]}"/><rect x="700" y="{y+4}" width="{40 + (i*13)%30}" height="6" rx="3" fill="{p["text"]}" opacity=".7"/>')
    a(f'<rect x="676" y="310" width="30" height="5" rx="2.5" fill="{p["accent"]}"/>')
    a(f'<rect x="684" y="326" width="64" height="6" rx="3" fill="{p["text"]}" opacity=".7"/>')
    a(f'<rect x="700" y="338" width="80" height="4" rx="2" fill="{p["highest"]}"/><rect x="700" y="338" width="24" height="4" rx="2" fill="{p["accent"]}"/>')
    # page
    a(f'<rect x="806" y="96" width="414" height="284" rx="20" fill="{p["surface"]}"/>')
    a(f'<rect x="864" y="108" width="248" height="22" rx="11" fill="{p["high"]}"/>')
    a(f'<rect x="872" y="115" width="38" height="8" rx="4" fill="{p["text"]}" opacity=".6"/><rect x="920" y="112" width="74" height="14" rx="7" fill="{p["accent"]}"/>')
    for i, cx in enumerate([822, 838, 852]):
        a(f'<circle cx="{cx}" cy="119" r="4" fill="{p["dim"]}" opacity=".7"/>')
    a(f'<rect x="1150" y="108" width="52" height="22" rx="11" fill="{p["highest"]}"/><rect x="1152" y="110" width="24" height="18" rx="9" fill="{p["accent"]}"/>')
    # grid: folders, a thumbnail, files
    cols = [p["accent"], p["accent"], p["accent"], p["accent"]]
    for r in range(2):
        for c in range(5):
            x0 = 826 + c * 78
            y0 = 146 + r * 106
            idx = r * 5 + c
            if idx == 1:  # selected folder
                a(f'<rect x="{x0-8}" y="{y0-10}" width="66" height="88" rx="16" fill="{p["accent"]}" opacity=".22"/>')
                a(f'<circle cx="{x0-1}" cy="{y0-3}" r="7" fill="{p["accent"]}"/><path d="M{x0-4} {y0-3}l2 2 4-4" stroke="{p["on"]}" stroke-width="1.8" fill="none" stroke-linecap="round"/>')
            if idx in (6,):
                a(f'<rect x="{x0}" y="{y0}" width="50" height="40" rx="8" fill="url(#badge)" opacity=".85"/>')
                a(f'<circle cx="{x0+36}" cy="{y0+11}" r="5" fill="{p["bg"]}" opacity=".6"/><path d="M{x0} {y0+34}l14-14 10 10 8-6 18 16H{x0}z" fill="{p["bg"]}" opacity=".35"/>')
            elif idx in (7, 8):
                tint = p["accent3"] if idx == 7 else p["accent2"]
                a(f'<rect x="{x0+6}" y="{y0-2}" width="38" height="46" rx="10" fill="{tint}" opacity=".22"/>')
                a(f'<rect x="{x0+16}" y="{y0+10}" width="18" height="12" rx="3" fill="{tint}"/>')
                a(f'<rect x="{x0+13}" y="{y0+30}" width="24" height="8" rx="4" fill="{tint}"/>')
            elif idx == 9:
                continue
            else:
                a(folder(x0, y0, 50, cols[idx % 4], p["back"]))
            a(f'<rect x="{x0+7}" y="{y0+54}" width="36" height="6" rx="3" fill="{p["text"]}" opacity=".7"/>')
    a(f'<rect x="822" y="362" width="60" height="5" rx="2.5" fill="{p["dim"]}" opacity=".6"/>')
    a(f'<rect x="1120" y="362" width="44" height="4" rx="2" fill="{p["accent"]}"/><rect x="1168" y="362" width="34" height="4" rx="2" fill="{p["highest"]}"/>')
    a('</g>')
    a('</svg>')
    return "\n".join(s)


for t in THEMES:
    (root / f"docs/assets/banner-{t}.svg").write_text(banner(t) + "\n")
print("wrote docs/assets/banner-dark.svg, banner-light.svg")
