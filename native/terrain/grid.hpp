#pragma once

#include <algorithm>
#include <array>
#include <cmath>

#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3i.hpp>

#include "terrain_math.hpp"

namespace terrain {

constexpr int Step = 4;
constexpr int Columns = 45;
constexpr double LaneWidth = 3.65;

struct VillageSide {
    godot::Vector2 field;
    bool farmyard, has_path;
};

struct Parameters {
    Biome biome;
    int64_t start;
    double road_half_width, drivable_half_width;
    VillageSide village[2];
    Transition transition;
    double giant_center;
};

struct Span {
    double from, to, near_split, far_split;
    bool median;
};

// Même hash que TerrainGrid.sample, y compris si le moteur le fait évoluer.
inline double sample(int band, int z, int salt) {
    return (godot::Variant(godot::Vector3i(band, z, salt)).hash() & 0xffffu) / 65535.0;
}

inline double base_offset(double offset, const Parameters &params) {
    const double extra = params.road_half_width - 1.5 * LaneWidth;
    return std::copysign(std::max(0.0, std::abs(offset) - extra), offset);
}

inline double base_x(double z) {
    return 11.0 * std::sin(z * 0.012) + 8.0 * std::sin(z * 0.022 + 0.7);
}

// Même décomposition en 60 portions que Road.road_x, y compris derrière le
// départ. Conserver l'arrondi du Vector2 qui porte la sécante des lignes droites.
inline double road_x(double z) {
    constexpr double period = 6.283185307179586 / 0.001;
    constexpr double length = period / 60;
    constexpr double half = length * 0.5;
    double phase = std::fmod(z, period);
    if (phase < 0.0) phase += period;
    const double position = phase / length;
    const int section = static_cast<int>(position);
    const double t = 2.0 * (position - section) - 1.0;
    const double x = base_x(z);
    double offset = 0.0;
    switch (section) {
        case 2: case 8: case 14: case 20: case 26: case 33: case 40: case 47: case 56: {
            const double center = (section + 0.5) * length;
            const double a = base_x(center - length / 3.0);
            const double b = base_x(center + length / 3.0);
            const godot::Vector2 line((a + b) * 0.5, (b - a) / (2.0 * (length / 3.0)));
            const double u = std::min(1.0, (1.0 - std::abs(t)) * half / (length * 0.30));
            const double weight = u * u * u * (10.0 + u * (-15.0 + 6.0 * u));
            return lerp(x, line.x + line.y * t * half, weight);
        }
        case 4: case 23: case 42: offset = -3.8; break;
        case 11: case 30: case 57: offset = 3.8; break;
        case 5: offset = -1.7; break;
        case 16: offset = -2.2; break;
        case 27: offset = -1.6; break;
        case 34: offset = 2.2; break;
        case 48: offset = 1.8; break;
        case 53: offset = 2.4; break;
        case 38: offset = t * -5.5; break;
        case 55: offset = t * 5.5; break;
        case 1: case 50: offset = t * 5.0; break;
        case 25: case 44: offset = t * -5.0; break;
        case 13: case 32: offset = t * 6.0; break;
        case 7: case 21: offset = t * -6.0; break;
    }
    const double envelope = 1.0 - t * t;
    return x + offset * envelope * envelope * envelope;
}

// Une rangée peut tomber exactement sur une borne de tour non entière.
inline godot::PackedVector3Array make_row(const Parameters &params, double z, double plaza,
        const double *bands, const double *jitter) {
    godot::PackedVector3Array points;
    points.resize(Columns);
    auto *out = points.ptrw();
    const int salt = static_cast<int>(std::floor(z));
    const double border = std::abs(z - params.transition.marker);
    const bool regular = params.biome == Biome::salines || params.biome == Biome::harbor;
    for (int i = 0; i < Columns; ++i) {
        double offset = bands[i];
        double shift = 0.0;
        if (!regular && jitter[i] > 0 && border > 0.00001) {
            offset += jitter[i] * (2.0 * sample(i, salt, 19) - 1.0);
            shift = std::min({jitter[i], 1.2, border * 0.86}) * (2.0 * sample(i, salt, 23) - 1.0);
        }
        const double lateral = base_offset(offset, params);
        double y = height(params.biome, lateral, z + shift, params.transition) + GroundY;
        if (std::isfinite(params.giant_center)) {
            y = giant_height(params.biome, y, lateral, z + shift, params.giant_center);
        }
        if (plaza > 0.0) {
            const double edge = params.drivable_half_width + plaza * 7.0;
            y = lerp(y, GroundY, smoothstep(0.0, 0.55, plaza) *
                    (1.0 - smoothstep(edge, edge + 5.0, std::abs(offset))));
        }
        out[i] = godot::Vector3(road_x(z + shift) + offset, y, params.start - z - shift);
    }
    return points;
}

} // namespace terrain
