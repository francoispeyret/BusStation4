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
constexpr int Rows = 19;
constexpr int Columns = 45;
constexpr double GroundY = -0.06;
constexpr double LaneWidth = 3.65;

struct VillageSide {
    godot::Vector2 field;
    bool farmyard, has_path;
};

struct Parameters {
    Biome biome;
    int start;
    double road_half_width, drivable_half_width;
    VillageSide village[2];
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

// arcade/road.gd. Seules les portions 0 à 6 sont accessibles dans la fenêtre
// du protocole (72 à 720 m). La sécante est stockée en Vector2, comme en jeu.
inline double road_x(double z) {
    constexpr double length = (6.283185307179586 / 0.001) / 60;
    const double position = z / length;
    const int section = static_cast<int>(position);
    const double t = 2.0 * (position - section) - 1.0;
    const double x = base_x(z);
    if (section == 2) {
        static const godot::Vector2 line = [] {
            const double a = base_x(2.5 * length - length / 3.0);
            const double b = base_x(2.5 * length + length / 3.0);
            return godot::Vector2((a + b) * 0.5, (b - a) / (2.0 * (length / 3.0)));
        }();
        const double u = std::min(1.0, (1.0 - std::abs(t)) * (length * 0.5) / (length * 0.30));
        const double weight = u * u * u * (10.0 + u * (-15.0 + 6.0 * u));
        return lerp(x, line.x + line.y * t * (length * 0.5), weight);
    }
    const double offset = section == 1 ? 5.0 * t : section == 4 ? -3.8 : section == 5 ? -1.7 : 0.0;
    const double envelope = 1.0 - t * t;
    return x + offset * envelope * envelope * envelope;
}

// Les bandes et leurs amplitudes proviennent de la grille du jeu. Renvoyer
// les rangées permet de réutiliser ces mêmes sommets pour asseoir le décor.
inline godot::PackedVector3Array make_row(const Parameters &params, int row,
        const double *bands, const double *jitter) {
    godot::PackedVector3Array points;
    points.resize(Columns);
    auto *out = points.ptrw();
    const int z = params.start + row * Step;
    const bool regular = params.biome == Biome::salines || params.biome == Biome::harbor;
    for (int i = 0; i < Columns; ++i) {
        double offset = bands[i];
        double shift = 0.0;
        if (!regular && jitter[i] > 0) {
            offset += jitter[i] * (2.0 * sample(i, z, 19) - 1.0);
            shift = std::min(jitter[i], 1.2) * (2.0 * sample(i, z, 23) - 1.0);
        }
        const double y = height(params.biome, base_offset(offset, params), z + shift) + GroundY;
        out[i] = godot::Vector3(road_x(z + shift) + offset, y, params.start - z - shift);
    }
    return points;
}

} // namespace terrain
