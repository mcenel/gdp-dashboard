from __future__ import annotations

import argparse
import hashlib
from dataclasses import dataclass
from typing import Dict, List, Tuple, Optional
import pandas as pd
import swisseph as swe  # Swiss Ephemeris

# --------------------------- Configurazione ---------------------------

PLANET_NAMES: Dict[int, str] = {
    0: "Sole", 1: "Luna", 2: "Mercurio", 3: "Venere", 4: "Marte",
    5: "Giove", 6: "Saturno", 7: "Urano", 8: "Nettuno", 9: "Plutone",
}
PLANETS_LIST: List[int] = list(PLANET_NAMES.keys())

# Aspetti standard
ASPECT_TYPES: Dict[str, float] = {
    "conj": 0.0,     # Congiunzione
    "opp": 180.0,    # Opposizione
    "tri": 120.0,    # Trigono
    "squ": 90.0,     # Quadrato
    "sex": 60.0,     # Sestile
    "qcx": 150.0,    # Quincunce
    "sxt": 30.0,     # Semisestile
}
ASPECT_LABELS_IT: Dict[str, str] = {
    "conj": "Congiunzione", "opp": "Opposizione", "tri": "Trigono",
    "squ": "Quadrato", "sex": "Sestile", "qcx": "Quincunce", "sxt": "Semisestile",
}

# Orbite differenziate
ORB_MAP: Dict[str, Dict[str, float]] = {
    "DEFAULT": {"DEFAULT": 6.0},
    "Sole": {"DEFAULT": 8.0, "conj": 10.0, "opp": 9.0},
    "Luna": {"DEFAULT": 9.0, "conj": 12.0, "opp": 10.0},
    "Mercurio": {"DEFAULT": 5.0},
    "Venere": {"DEFAULT": 5.0},
    "Marte": {"DEFAULT": 6.0},
    "qcx": {"DEFAULT": 2.5},
    "sxt": {"DEFAULT": 2.0},
}

DEFAULT_LAT_THRESHOLD: float = 5.0

# Input esempi (UTC, ora decimale)
BIRTH_MAURO: Tuple[int, int, int, float] = (1973, 1, 28, 19.0)
BIRTH_ELENA: Tuple[int, int, int, float] = (1969, 10, 4, 12.0)
DATE_EVENT: Tuple[int, int, int, float] = (2025, 11, 13, 10.0)

# Imposta path effemeridi (vuoto = default di libreria)
swe.set_ephe_path("")

# --------------------------- Utility ---------------------------

def jd_from_tuple(date_tuple: Tuple[int, int, int, float]) -> float:
    """Julian Day (UT, gregoriano)."""
    y, m, d, h = date_tuple
    return swe.julday(y, m, d, h, swe.GREG_CAL)


def angular_diff(a_deg: float, b_deg: float) -> float:
    """Differenza angolare minima [0,180]."""
    return abs(((a_deg - b_deg + 180.0) % 360.0) - 180.0)


def fmt_deg(x: float, precision: int = 4) -> str:
    """Formato longitudine in gradi."""
    return f"{x:.{precision}f}°"


def event_label(date_tuple: Tuple[int, int, int, float]) -> str:
    """gg/mm/aaaa."""
    y, m, d, _ = date_tuple
    return f"{d:02d}/{m:02d}/{y}"


def safe_to_markdown(df: pd.DataFrame, **kwargs) -> str:
    if df is None or df.empty:
        return "_Nessun dato_"
    try:
        return df.to_markdown(**kwargs)
    except ImportError:
        # pandas.to_markdown richiede ``tabulate``; in ambienti minimal può non
        # essere installato. Fallback su ``to_string`` per garantire output.
        return df.to_string()

# --------------------------- Calcolo posizioni ---------------------------


@dataclass(frozen=True)
class BodyPos:
    lon: float
    lat: float


def _swe_calc_ut(jd_ut: float, pid: int, flags: int) -> BodyPos:
    """Wrapper con controllo retflag; usa velocità per qualità dati."""
    try:
        res, retflag = swe.calc_ut(jd_ut, pid, flags)
    except Exception as e:
        # Per ambienti senza file .se1, .se2
        raise RuntimeError(f"swe.calc_ut exception for pid={pid}: {e}") from e
    if retflag < 0:
        # Perché: retflag negativo è errore secondo pyswisseph
        raise RuntimeError(f"swe.calc_ut error retflag={retflag} for pid={pid}")
    return BodyPos(float(res[0]), float(res[1]))


def calc_positions(jd_ut: float, prefer: str = "SWIEPH") -> Dict[str, Dict[str, float]]:
    """
    Lon/lat eclittiche geocentriche per pianeti principali.
    Preferisce SWIEPH, fallback a MOSEPH.
    """
    flg_speed = swe.FLG_SPEED  # migliora accuratezza di Δ
    flags_primary = swe.FLG_SWIEPH | flg_speed
    flags_fallback = swe.FLG_MOSEPH | flg_speed

    def _run(flags: int) -> Dict[str, Dict[str, float]]:
        out: Dict[str, Dict[str, float]] = {}
        for pid in PLANETS_LIST:
            pos = _swe_calc_ut(jd_ut, pid, flags)
            out[PLANET_NAMES[pid]] = {"lon": pos.lon, "lat": pos.lat}
        return out

    try:
        return _run(flags_primary if prefer.upper() == "SWIEPH" else flags_fallback)
    except RuntimeError:
        # Perché: garantire robustezza senza hard fail quando mancano effemeridi
        return _run(flags_fallback)

# --------------------------- Aspetti ---------------------------


def get_orb(name_a: str, name_b: str, asp_key: str) -> float:
    """
    Priorità: aspetto → pianeta A (per aspetto|default) → pianeta B → default.
    """
    if asp_key in ORB_MAP:
        return ORB_MAP[asp_key].get("DEFAULT", ORB_MAP["DEFAULT"]["DEFAULT"])
    if name_a in ORB_MAP:
        return ORB_MAP[name_a].get(asp_key, ORB_MAP[name_a].get("DEFAULT", ORB_MAP["DEFAULT"]["DEFAULT"]))
    if name_b in ORB_MAP:
        return ORB_MAP[name_b].get(asp_key, ORB_MAP[name_b].get("DEFAULT", ORB_MAP["DEFAULT"]["DEFAULT"]))
    return ORB_MAP["DEFAULT"]["DEFAULT"]


def detect_aspects(
    pos_a: Dict[str, Dict[str, float]],
    pos_b: Dict[str, Dict[str, float]],
    label_a: str,
    label_b: str,
    lat_threshold: float = DEFAULT_LAT_THRESHOLD,
) -> List[Dict[str, object]]:
    """
    Aspetti maggiori + minori (quincunce, semisestile).
    Peso 1.0 se |Δlat| ≤ soglia, altrimenti 0.5.
    """
    rows: List[Dict[str, object]] = []
    for name_a, va in pos_a.items():
        for name_b, vb in pos_b.items():
            if (name_a == name_b) and (label_a == label_b):
                continue
            diff = angular_diff(va["lon"], vb["lon"])
            dlat = abs(va["lat"] - vb["lat"])
            for asp_key, angle in ASPECT_TYPES.items():
                orb_max = get_orb(name_a, name_b, asp_key)
                orb = abs(diff - angle)
                if orb <= orb_max:
                    rows.append(
                        {
                            "P1": name_a,
                            "P2": name_b,
                            "Aspect": ASPECT_LABELS_IT.get(asp_key, asp_key),
                            "Aspect_key": asp_key,
                            "Angle": round(angle, 2),
                            "Diff_long": round(diff, 2),
                            "Orb": round(orb, 2),
                            "Max_Orb": round(orb_max, 2),
                            "Delta_lat": round(dlat, 2),
                            "Weight": 1.0 if dlat <= lat_threshold else 0.5,
                            "Subj1": label_a,
                            "Subj2": label_b,
                        }
                    )
    # Ordinamento stabile: priorità orb più stretto, poi angolo target, poi pianeti
    rows.sort(key=lambda r: (r["Orb"], r["Angle"], r["P1"], r["P2"]))
    return rows

# --------------------------- Pipeline ---------------------------


def _reorder(df: pd.DataFrame) -> pd.DataFrame:
    if df is None or df.empty:
        return df
    cols_base = ["P1", "P2", "Aspect", "Angle", "Diff_long", "Orb", "Max_Orb", "Weight", "Subj1", "Subj2"]
    cols = [c for c in cols_base if c in df.columns]
    return df[cols]


def build_tables(
    birth_a: Tuple[int, int, int, float] = BIRTH_MAURO,
    birth_b: Tuple[int, int, int, float] = BIRTH_ELENA,
    event_dt: Tuple[int, int, int, float] = DATE_EVENT,
) -> Tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """Posizioni e aspetti."""
    jd_a = jd_from_tuple(birth_a)
    jd_b = jd_from_tuple(birth_b)
    jd_ev = jd_from_tuple(event_dt)

    pos_a = calc_positions(jd_a)
    pos_b = calc_positions(jd_b)
    pos_ev = calc_positions(jd_ev)

    col_event = f"Transit ({event_label(event_dt)})"
    pos_summary = {"Pianeta": [], "A (Radix)": [], "B (Radix)": [], col_event: []}
    for pname in PLANET_NAMES.values():
        if pname in pos_a and pname in pos_b and pname in pos_ev:
            pos_summary["Pianeta"].append(pname)
            pos_summary["A (Radix)"].append(fmt_deg(pos_a[pname]["lon"]))
            pos_summary["B (Radix)"].append(fmt_deg(pos_b[pname]["lon"]))
            pos_summary[col_event].append(fmt_deg(pos_ev[pname]["lon"]))
    df_pos = pd.DataFrame(pos_summary).set_index("Pianeta")

    df_AB = pd.DataFrame(detect_aspects(pos_a, pos_b, "A", "B"))
    df_TA = pd.DataFrame(detect_aspects(pos_ev, pos_a, "Transit", "A"))
    df_TB = pd.DataFrame(detect_aspects(pos_ev, pos_b, "Transit", "B"))

    return df_pos, _reorder(df_AB), _reorder(df_TA), _reorder(df_TB)

# --------------------------- Rendering ---------------------------


def build_markdown_block(
    df_pos: pd.DataFrame,
    df_AB: pd.DataFrame,
    df_TA: pd.DataFrame,
    df_TB: pd.DataFrame,
    birth_a: Tuple[int, int, int, float],
    birth_b: Tuple[int, int, int, float],
    event_dt: Tuple[int, int, int, float],
) -> str:
    """Blocco markdown certificato."""
    ev_label = event_label(event_dt)

    def format_table(df: pd.DataFrame, subject_swap: bool = False) -> str:
        if df is None or df.empty:
            return "_Nessun aspetto entro le orbite configurate_"
        if subject_swap:
            df_fmt = df.rename(columns={"P2": "Radix", "P1": "Transit"})
            cols = ["Transit", "Radix", "Aspect", "Angle", "Diff_long", "Orb", "Max_Orb", "Weight"]
        else:
            df_fmt = df.copy()
            cols = ["P1", "P2", "Aspect", "Angle", "Diff_long", "Orb", "Max_Orb", "Weight"]
        cols = [c for c in cols if c in df_fmt.columns]
        try:
            return df_fmt[cols].to_markdown(index=False, floatfmt=".2f")
        except ImportError:
            return df_fmt[cols].to_string(index=False)

    fatti_md = f"""
### FATTI ASTRONOMICI ESTRATTI CERTIFICATI (Runtime SWIEPH/MOSEPH)
* **Soggetto A (Radix)**: {birth_a[2]:02d}/{birth_a[1]:02d}/{birth_a[0]} @ {birth_a[3]:.1f} UTC
* **Soggetto B (Radix)**: {birth_b[2]:02d}/{birth_b[1]:02d}/{birth_b[0]} @ {birth_b[3]:.1f} UTC
* **Data di Calcolo (Evento)**: {ev_label} @ {event_dt[3]:.1f} UTC
* **Metodo Orbite**: Differenziate (Pianeta/Aspetto)

**TABELLA POSIZIONI (Longitudine Eclittica)**
{safe_to_markdown(df_pos, floatfmt=".4f")}

**TABELLA A: SINASTRIA A–B (Radix vs Radix)**
(Asse maggiore + Quincunce/Semisestile)
{format_table(df_AB)}

**TABELLA B: TRANSITI SU A (Transit vs Radix)**
{format_table(df_TA, subject_swap=True)}

**TABELLA C: TRANSITI SU B (Transit vs Radix)**
{format_table(df_TB, subject_swap=True)}
""".strip()
    return fatti_md


def build_footer(
    fatti_md: str,
    birth_a: Tuple[int, int, int, float],
    birth_b: Tuple[int, int, int, float],
    event_dt: Tuple[int, int, int, float],
    lat_threshold: float = DEFAULT_LAT_THRESHOLD,
) -> str:
    """
    Hash include fatti + configurazioni chiave per riproducibilità.
    """
    cfg_blob = {
        "ASPECT_TYPES": ASPECT_TYPES,
        "ORB_MAP": ORB_MAP,
        "LAT_THR": lat_threshold,
        "BIRTH_A": birth_a,
        "BIRTH_B": birth_b,
        "EVENT": event_dt,
    }
    cfg_bytes = str(cfg_blob).encode("utf-8")
    audit_hash_value = hashlib.sha256(fatti_md.encode("utf-8") + cfg_bytes).hexdigest()
    footer = (
        f"AUDIT_HASH: {audit_hash_value}\n"
        f"L-TC: FATTI_CERTIFICATI (Dati generati in-runtime)\n"
        f"CHECKLIST: PARZIALMENTE_VERIFICABILE (Fallback MOSEPH abilitato)\n"
        f"MOD_ORB: DIFFERENZIATE (Pianeta/Aspetto)"
    )
    return footer

# --------------------------- I/O e Main ---------------------------


def save_outputs(
    out_prefix: str,
    fatti_md: str,
    footer: str,
    df_pos: pd.DataFrame,
    df_AB: pd.DataFrame,
    df_TA: pd.DataFrame,
    df_TB: pd.DataFrame,
    save_md: bool,
    save_csv: bool,
) -> None:
    """Scrittura file. Perché: abilitare audit esterno e post-processing."""
    if save_md:
        md_path = f"{out_prefix}.md"
        with open(md_path, "w", encoding="utf-8") as f:
            f.write("--- BLOCCO INIZIEZIONE DATI ---\n")
            f.write("INIZIO_FATTI_CERTIFICATI\n")
            f.write(fatti_md + "\n")
            f.write("FINE_FATTI_CERTIFICATI\n")
            f.write("INIZIO_FOOTER_TECNICO\n")
            f.write(footer + "\n")
            f.write("FINE_FOOTER_TECNICO\n")
        print(f"[OK] Markdown salvato: {md_path}")

    if save_csv:
        for name, df in {
            "pos": df_pos.reset_index(),
            "AB": df_AB,
            "TA": df_TA,
            "TB": df_TB,
        }.items():
            path = f"{out_prefix}_{name}.csv"
            (df if df is not None else pd.DataFrame()).to_csv(path, index=False, encoding="utf-8")
            print(f"[OK] CSV salvato: {path}")


def main(
    save_md: bool = False,
    save_csv: bool = False,
    out_prefix: str = "astro_out",
    birth_a: Tuple[int, int, int, float] = BIRTH_MAURO,
    birth_b: Tuple[int, int, int, float] = BIRTH_ELENA,
    event_dt: Tuple[int, int, int, float] = DATE_EVENT,
) -> int:
    """Esegue la pipeline e stampa output certificato."""
    try:
        df_pos, df_AB, df_TA, df_TB = build_tables(birth_a, birth_b, event_dt)
        fatti_md = build_markdown_block(df_pos, df_AB, df_TA, df_TB, birth_a, birth_b, event_dt)
        footer = build_footer(fatti_md, birth_a, birth_b, event_dt)

        print("--- BLOCCO INIZIEZIONE DATI ---")
        print("INIZIO_FATTI_CERTIFICATI")
        print(fatti_md)
        print("FINE_FATTI_CERTIFICATI")
        print("INIZIO_FOOTER_TECNICO")
        print(footer)
        print("FINE_FOOTER_TECNICO")
        print("--- FINE BLOCCHI DATI ---")

        save_outputs(out_prefix, fatti_md, footer, df_pos, df_AB, df_TA, df_TB, save_md, save_csv)
        return 0
    except Exception as e:
        print(f"[FATAL] Pipeline error: {e}")
        return 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Astro aspects pipeline (Swiss Ephemeris).")
    parser.add_argument("--save-md", action="store_true", help="Salva il blocco markdown.")
    parser.add_argument("--save-csv", action="store_true", help="Salva CSV posizioni e aspetti.")
    parser.add_argument("--out-prefix", type=str, default="astro_out", help="Prefisso file di output.")
    # Input opzionali via CLI (yyyy mm dd hh.dec)
    parser.add_argument("--birth-a", nargs=4, type=float, metavar=("YYYY", "MM", "DD", "HDEC"))
    parser.add_argument("--birth-b", nargs=4, type=float, metavar=("YYYY", "MM", "DD", "HDEC"))
    parser.add_argument("--event", nargs=4, type=float, metavar=("YYYY", "MM", "DD", "HDEC"))

    args = parser.parse_args()

    def _tuple4(v: Optional[List[float]], default: Tuple[int, int, int, float]) -> Tuple[int, int, int, float]:
        if not v:
            return default
        y, m, d, h = v
        return int(y), int(m), int(d), float(h)

    exit_code = main(
        save_md=args.save_md,
        save_csv=args.save_csv,
        out_prefix=args.out_prefix,
        birth_a=_tuple4(args.birth_a, BIRTH_MAURO),
        birth_b=_tuple4(args.birth_b, BIRTH_ELENA),
        event_dt=_tuple4(args.event, DATE_EVENT),
    )
    raise SystemExit(exit_code)
