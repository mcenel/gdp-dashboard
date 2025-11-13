"""Minimal stub of the Swiss Ephemeris API used in astro_aspects_pipeline.

This fallback implementation is *not* astronomically accurate. It exists so the
pipeline can run in environments where the ``swisseph`` binary distribution is
unavailable (for example, offline CI containers). The functions replicate the
subset of the public interface required by ``astro_aspects_pipeline`` and return
repeatable pseudo-ephemeris data.
"""
from __future__ import annotations

from dataclasses import dataclass
import math
from typing import List, Tuple

# Public constants -----------------------------------------------------------

GREG_CAL: int = 1
FLG_SPEED: int = 1 << 8
FLG_SWIEPH: int = 1 << 0
FLG_MOSEPH: int = 1 << 1


# Internal helpers -----------------------------------------------------------

def _to_julian_day(year: int, month: int, day: int, hour: float) -> float:
    """Convert a Gregorian calendar date to Julian Day (UTC).

    The implementation follows the algorithm from Jean Meeus, "Astronomical
    Algorithms" (2nd ed.), chapter 7. Using the same routine as ``swisseph``
    keeps day boundaries aligned with the upstream library.
    """
    if month <= 2:
        year -= 1
        month += 12

    a = year // 100
    b = 2 - a + (a // 4)
    day_fraction = hour / 24.0
    jd = int(365.25 * (year + 4716))
    jd += int(30.6001 * (month + 1))
    jd += day + b - 1524.5
    return jd + day_fraction


def set_ephe_path(_path: str) -> None:  # pragma: no cover - simple setter
    """Compatibility shim – the real library stores the ephemeris directory."""
    # Nothing to do for the stub implementation.


# Public API ----------------------------------------------------------------

def julday(year: int, month: int, day: int, hour: float, _calendar: int) -> float:
    """Return the Julian Day for the given Gregorian calendar date."""
    return _to_julian_day(year, month, day, hour)


@dataclass
class _BodyState:
    lon: float
    lat: float
    distance: float
    lon_speed: float
    lat_speed: float
    rad_speed: float


def _compute_body_state(jd: float, planet_id: int) -> _BodyState:
    """Generate deterministic pseudo positions for the requested planet.

    The intent is to provide stable numbers that mimic the dynamic range of the
    actual Swiss Ephemeris output without claiming any astronomical accuracy.
    """
    # ``planet_id`` ranges 0–9 in the pipeline. We craft orbital periods using
    # a simple harmonic model scaled by the planet identifier to ensure distinct
    # motions across bodies.
    base_frequency = (planet_id + 1) * 0.98564736  # approx. degrees per day
    lon = (jd * base_frequency) % 360.0
    lat = math.sin(math.radians(lon * 2.0)) * (2.0 + planet_id * 0.1)

    # Provide pseudo distance and angular speeds – purely heuristic values.
    distance = 1.0 + (planet_id * 0.1)
    lon_speed = base_frequency / 365.25
    lat_speed = math.cos(math.radians(lon)) * 0.01
    rad_speed = 0.0
    return _BodyState(lon, lat, distance, lon_speed, lat_speed, rad_speed)


def calc_ut(jd_ut: float, planet_id: int, _flags: int) -> Tuple[List[float], int]:
    """Return pseudo orbital elements for ``planet_id`` at ``jd_ut``.

    The real Swiss Ephemeris returns a tuple ``(values, retflag)`` with ``values``
    containing at least longitude, latitude, distance and their respective
    velocities. ``retflag`` is positive on success. We mirror that structure so
    the rest of the pipeline can run unmodified.
    """
    state = _compute_body_state(jd_ut, planet_id)
    values = [
        state.lon,
        state.lat,
        state.distance,
        state.lon_speed,
        state.lat_speed,
        state.rad_speed,
    ]
    return values, 1
