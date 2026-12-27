"""Latitude and longitude to local meters on the WGS84 ellipsoid.

x points east and z points south, as in the game (north is -Z). The error stays
below a few centimeters across the whole municipality.
"""
import math

A = 6378137.0
F = 1 / 298.257223563
E2 = F * (2 - F)


class Projection:
    def __init__(self, lat, lon):
        self.lat, self.lon = lat, lon
        self._sin, self._cos = math.sin(math.radians(lat)), math.cos(math.radians(lat))
        self._origin = self._ecef(lat, lon)

    @staticmethod
    def _ecef(lat, lon):
        phi, lam = math.radians(lat), math.radians(lon)
        n = A / math.sqrt(1 - E2 * math.sin(phi) ** 2)
        return n * math.cos(phi) * math.cos(lam), n * math.cos(phi) * math.sin(lam), n * (1 - E2) * math.sin(phi)

    def to_local(self, lat, lon):
        dx, dy, dz = (a - b for a, b in zip(self._ecef(lat, lon), self._origin))
        lam = math.radians(self.lon)
        east = -math.sin(lam) * dx + math.cos(lam) * dy
        north = -self._sin * (math.cos(lam) * dx + math.sin(lam) * dy) + self._cos * dz
        return east, -north

    def to_geo(self, x, z):
        lat = self.lat - z / 110650.0
        lon = self.lon + x / (111320.0 * self._cos)
        for _ in range(4):
            px, pz = self.to_local(lat, lon)
            lat -= (z - pz) / 110650.0
            lon += (x - px) / (111320.0 * self._cos)
        return lat, lon
