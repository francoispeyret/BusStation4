#pragma once

#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <algorithm>
#include <cmath>
#include <limits>

namespace terrain {

using godot::Color;
using godot::Vector3;

// Ordre de Run.BIOMES. Le banc couvre les tronçons homogènes, sans raccord
// entre paysages ni modification du relief par un géant.
enum class Biome {
    hills, flowers, village, forest, mesa, desert, beach, bridge,
    city, snow, canyon, caldera, geode, salines, savanna, harbor
};

inline double lerp(double a, double b, double t) {
    return a + (b - a) * t;
}

inline double smoothstep(double a, double b, double x) {
    const double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

inline double sign(double x) {
    return (x > 0) - (x < 0);
}

// Comme Terrain.WATER_LEVELS et Terrain.height(), ces valeurs sont relatives
// au niveau du sol. TerrainGrid ajoute GROUND_Y aux deux au même endroit.
inline double water_level(Biome biome) {
    switch (biome) {
        case Biome::harbor: return -1.49;
        case Biome::salines:
        case Biome::geode: return -0.72;
        case Biome::caldera: return -2.35;
        case Biome::flowers: return -0.46;
        case Biome::mesa: return -0.68;
        case Biome::desert: return -0.58;
        case Biome::beach: return -1.70;
        case Biome::bridge: return -4.4;
        default: return -std::numeric_limits<double>::infinity();
    }
}

inline double basin(double x, double z, double period, double center_z,
                    double shore, double rx, double rz) {
    const auto cycle = static_cast<int>(std::floor((z - center_z) / period + 0.5));
    const double dx = (x - (cycle % 2 ? -shore : shore)) / rx;
    const double dz = (z - cycle * period - center_z) / rz;
    return dx * dx + dz * dz;
}

inline double lake(double x, double z) {
    return basin(x, z, 288, 108, 29, 16, 38);
}

inline double oasis(double x, double z) {
    return basin(x, z, 432, 180, 26, 14, 29);
}

inline double tide(double z) {
    return 20 + 0.95 * std::sin(z * 0.065) + 0.75 * std::cos(z * 0.024);
}

inline double wind(double x, double z) {
    return std::sin(x * 0.139 + z * 0.034 + 1.55 * std::sin(z * 0.016));
}

inline double shore_distance(Biome biome, double x, double z) {
    using std::abs;
    using std::cos;
    using std::sin;
    switch (biome) {
        case Biome::flowers: {
            const double bend = 4.0 * sin(x * 0.12) + 1.7 * sin(x * 0.23);
            const double stream_z = 324.0 + 720.0 * std::round((z - 324.0) / 720.0) + bend;
            return std::min(4.2 - abs(z - stream_z), abs(x) - 14.5);
        }
        case Biome::geode:
            return std::min(-x - 12.9 - 0.67 * sin(0.23 * z), x + 61.0 + 2.4 * cos(0.07 * z));
        case Biome::caldera: {
            const double bank = 14.5 + 2.4 * cos(z * 0.081) + 1.4 * sin(z * 0.17)
                               + 8.5 * std::pow(0.5 + 0.5 * sin(z * 0.044), 4.0);
            return std::min(-x - bank, x + 76.0 + 8.0 * sin(z * 0.038));
        }
        case Biome::harbor: return x - 11.6;
        case Biome::salines: return abs(x) - 12.65;
        case Biome::mesa: return (1.03 - lake(x, z)) * 9.0;
        case Biome::desert: return (1.05 - oasis(x, z)) * 8.0;
        case Biome::beach: return x - tide(z) + 0.9;
        case Biome::bridge: return std::numeric_limits<double>::infinity();
        default: return 0.0;
    }
}

inline double shore_height(double distance, double level, double relief, double width, double drop) {
    if (distance < 0.0) {
        return level + std::max(-2.2, distance * drop);
    }
    return lerp(level, relief, smoothstep(0.0, width, distance));
}

inline double height(Biome biome, double x, double z) {
    using std::abs;
    using std::cos;
    using std::sin;
    const double offset = abs(x);
    double h = 0.0;
    switch (biome) {
        case Biome::hills:
        case Biome::flowers:
        case Biome::forest: {
            const double side = sign(x);
            const double ridge = 4.8 + 2.4 * sin(z * 0.030 + side * 1.5)
                               + 1.4 * cos(z * 0.018 + x * 0.040) + 0.9 * sin(z * 0.048 - x * 0.024);
            const double crest = 1.0 - abs(sin(z * 0.032 - x * 0.057 + side * 2.4));
            h = smoothstep(8.5, 42, offset) * ridge + smoothstep(23, 72, offset) * crest * crest * 9.0;
            if (biome == Biome::flowers) {
                const double slope = smoothstep(13, 50, offset) * (3.4 + 0.9 * sin(z * 0.05 + side));
                h = lerp(slope, h, smoothstep(41, 68, offset));
                h = shore_height(-shore_distance(biome, x, z), water_level(biome), h, 5.0, 0.4);
            } else if (biome == Biome::forest) {
                const double slope = 0.55 + 0.45 * sin(z * 0.062 + side * 2.0);
                h += smoothstep(13, 38, offset) * (2.1 + 6.4 * slope);
            }
            break;
        }
        case Biome::village:
            h = smoothstep(40, 69, offset) * (5.6 + 3.0 * sin(z * 0.026 + x * 0.048));
            break;
        case Biome::harbor:
            h = shore_height(-shore_distance(biome, x, z), water_level(biome), 0.0, 0.35, 0.70);
            break;
        case Biome::geode: {
            const double wall = smoothstep(13, 40, x) + smoothstep(59, 81, -x);
            const double ledge = wall * (6.2 + 2.4 * cos(z * 0.071) + 1.65 * sin(x * 0.58 - z * 0.13));
            h = shore_height(-shore_distance(biome, x, z), water_level(biome), ledge, 2.7, 0.68);
            break;
        }
        case Biome::caldera: {
            const double wall = x > 0.0 ? smoothstep(13, 60, offset) : 0.22 * smoothstep(79, 131, -x);
            const double ridge = 13.0 + 5.2 * sin(z * 0.022 + x * 0.042) + 2.4 * cos(z * 0.14);
            h = shore_height(-shore_distance(biome, x, z), water_level(biome), wall * ridge, 5.0, 0.62);
            break;
        }
        case Biome::salines:
            h = shore_height(-shore_distance(biome, x, z), water_level(biome), 0.0, 0.25, 0.44);
            break;
        case Biome::savanna: {
            const double plain = 1.34 + 0.77 * sin(0.038 * z + 0.028 * x) + 0.35 * cos(0.13 * z);
            h = smoothstep(13, 61, offset) * plain;
            h += smoothstep(75, 167, offset) * (3.4 + 2.2 * sin(z * 0.022));
            break;
        }
        case Biome::mesa: {
            const double terrace = smoothstep(10, 28, offset) * (4.4 + 2.7 * sin(x * 0.083 + z * 0.025));
            const double rise = terrace + smoothstep(27, 45, offset) * (4.5 + 2.2 * cos(x * 0.032 - z * 0.033));
            h = shore_height(lake(x, z) - 1.03, water_level(biome), rise, 0.53, 2.8);
            break;
        }
        case Biome::desert: {
            const double slope = std::clamp((offset - 7.4) / 22, 0.0, 1.0);
            double dune = slope * slope * (1 + wind(x, z)) * (4.4 + 2.1 * sin(z * 0.018 - x * 0.042));
            const double crest = 1.0 - abs(sin(z * 0.043 + x * 0.091 + 0.85 * cos(x * 0.033)));
            dune += smoothstep(18, 54, offset) * (2.5 + 6.8 * crest * crest);
            h = shore_height(oasis(x, z) - 1.05, water_level(biome), dune, 0.59, 2.1);
            break;
        }
        case Biome::beach:
            if (x < 0) {
                const double shelf = std::clamp((-x - 7) / 23, 0.0, 1.0);
                h = shelf * shelf * (7.5 + 3.2 * sin(z * 0.073 + x * 0.127) + 2.3 * cos(z * 0.033));
            } else {
                const double edge = tide(z) - 0.90;
                h = shore_height(edge - x, water_level(biome), 0.0, edge - 7.5, 0.17);
            }
            break;
        case Biome::bridge:
            h = -6.0;
            break;
        case Biome::snow: {
            const double drift = 3.85 + 1.85 * sin(z * 0.039 + x * 0.067) + 0.66 * cos(z * 0.083);
            const double crest = 1.0 - abs(sin(z * 0.036 + x * 0.048));
            h = smoothstep(7, 34, offset) * drift + smoothstep(28, 72, offset) * crest * 9.0;
            break;
        }
        case Biome::city:
        case Biome::canyon:
            break; // Terrain plat en dehors des modèles de décor.
    }
    return h > 0.0 ? h * std::clamp((offset - 12) / 4, 0.0, 1.0) : h;
}

inline Color rgb(unsigned hex, float alpha = 1.0f) {
    return Color(((hex >> 16) & 255) / 255.0f, ((hex >> 8) & 255) / 255.0f,
                 (hex & 255) / 255.0f, alpha);
}

inline Color water_color(Color depth, Color shallows, double shallow, double fleck) {
    const double mix = std::clamp(shallow + (fleck - 0.5) * 0.14, 0.0, 1.0);
    return Color(depth.lerp(shallows, mix), 0.25f);
}

// Salines.color_at() associe une couleur à tout un bassin, y compris au-delà
// des limites de la section courante.
inline Color brine_color(double x, double z) {
    constexpr unsigned brines[] = {
        0xee6997, 0xff9dbe, 0xb681d8, 0x68cdc4, 0xea86b4, 0x4bc0ce, 0xf781a2
    };
    const double offset = std::abs(x);
    if (offset >= 120.0) {
        return rgb(0x2263ad);
    }
    const int row = static_cast<int>(std::floor(z / 36.0));
    const int band = (offset >= 36) + (offset >= 56) + (offset >= 88);
    const int index = 3 * band + 2 * row + (x > 0.0);
    return rgb(brines[(index % 7 + 7) % 7]);
}

// Terrain.surface() est aussi la couleur du sol hors des raccords. Les calculs
// scalaires se font en double, les vecteurs et les couleurs gardent la précision
// de Godot pour reproduire les attributs des sommets.
inline Color surface(Biome biome, double x, double z, const Vector3 &normal, double fleck, bool water) {
    using std::abs;
    using std::cos;
    using std::sin;
    constexpr float land = 0.6f;
    double glaze = 0.27 * sin(x * 0.13 + z * 0.045);
    glaze += 0.18 * cos(x * 0.045 - z * 0.073) + 0.25 * (fleck - 0.5);
    glaze += normal.dot(Vector3(-0.78f, 0.0f, 0.35f));
    switch (biome) {
        case Biome::flowers:
            if (water) {
                const double depth = shore_distance(biome, x, z);
                return water_color(rgb(0x25849b), rgb(0x8fd3b5), 1 - smoothstep(0, 4, depth), fleck);
            }
            glaze += 0.22 * sin(x * 0.34 - z * 0.08);
            break;
        case Biome::hills: {
            const double crop = 0.91 * sin(z * 0.078 - x * 0.087) + 0.39 * cos(x * 0.18);
            const double strips = smoothstep(-0.02, 0.06, crop) * smoothstep(9.8, 21, abs(x));
            glaze += 0.51 * strips - 0.20;
            break;
        }
        case Biome::forest:
            glaze += 0.49 * cos(0.13 * z - 0.31 * x) - 0.25;
            break;
        case Biome::harbor:
            if (water) {
                const double depth = shore_distance(biome, x, z);
                return water_color(rgb(0x164568), rgb(0x36969b), 1 - smoothstep(0, 30, depth), fleck);
            }
            glaze *= 0.42;
            break;
        case Biome::geode:
            if (water) {
                const double depth = shore_distance(biome, x, z);
                return water_color(rgb(0x243264), rgb(0x554e88), 1 - smoothstep(0, 8, depth), fleck);
            }
            glaze += 0.26 * cos(0.39 * x - z * 0.24);
            break;
        case Biome::caldera:
            if (water) {
                const double depth = shore_distance(biome, x, z);
                return water_color(rgb(0x155064), rgb(0x448388), 1 - smoothstep(0, 13, depth), fleck);
            }
            glaze += 0.18 * cos(0.97 * x - z * 0.42);
            break;
        case Biome::salines:
            if (water) {
                const Color tint = brine_color(x, z);
                return water_color(tint, tint.lightened(0.13f), fleck, fleck);
            }
            break;
        case Biome::savanna:
            glaze += 0.16 * sin(0.42 * x + 0.11 * z) + wind(x, z) * 0.18;
            break;
        case Biome::mesa: {
            const double distance = lake(x, z);
            if (water) {
                return water_color(rgb(0x377789), rgb(0x87bbaf), distance / 1.03, fleck);
            }
            if (distance < 1.24) {
                return rgb(0xd7a981, land);
            }
            glaze += 0.24 * sin(x * 0.22 + z * 0.053);
            break;
        }
        case Biome::desert: {
            const double distance = oasis(x, z);
            if (water) {
                return water_color(rgb(0x387d87), rgb(0x99c9a9), distance / 1.05, fleck);
            }
            if (distance < 1.31) {
                return Color(rgb(0x789773).lerp(rgb(0xb8b982), std::max(0.0, distance - 1.05) / 0.26), land);
            }
            glaze += 0.24 * wind(x, z) - 0.28 * smoothstep(0.10, 0.42, 1.0 - normal.y);
            break;
        }
        case Biome::beach:
            if (water) {
                return water_color(rgb(0x2f748e), rgb(0xa4d6c6), 1 - smoothstep(-0.9, 33, x - tide(z)), fleck);
            }
            if (x < -18.0) {
                glaze -= 0.36 * smoothstep(18, 35, -x);
            }
            break;
        case Biome::bridge: {
            const double current = 0.22 + 0.16 * sin(x * 0.051 + z * 0.041) + 0.08 * cos(z * 0.088);
            return water_color(rgb(0x2d6783), rgb(0x579ead), current, fleck);
        }
        case Biome::village:
            glaze += 0.24 * sign(sin(z * 0.071 + x * 0.02));
            break;
        case Biome::city:
            return rgb(0xa9a4a8).lerp(rgb(0xb8afb0), fleck * 0.35);
        case Biome::snow:
            glaze -= 0.39 * smoothstep(0.06, 0.33, 1.0 - normal.y);
            break;
        case Biome::canyon:
            break;
    }

    // Terrain.PIGMENTS dans l'ordre de Biome. Le pont et la ville ont leurs
    // couleurs propres et retournent directement dans le switch ci-dessus.
    constexpr unsigned pigments[][3] = {
        {0x829856, 0x32725f, 0xe1b45e}, {0x87af56, 0x32795e, 0xe6c46c},
        {0xa6a776, 0x67816d, 0xd9ba84}, {0x477550, 0x184545, 0xb6bf5a},
        {0xbd7464, 0x834963, 0xefa979}, {0xd6a36f, 0xa66770, 0xf3cd87},
        {0xdbb78c, 0xaa747a, 0xefd3a7}, {0, 0, 0},
        {0x9197a1, 0x625a73, 0xbdb1b5}, {0xc6dce1, 0x7697b4, 0xf5edde},
        {0xda8862, 0x914860, 0xffc183}, {0x54537b, 0x242843, 0xa77688},
        {0x30355b, 0x171733, 0x575584}, {0xf8dacd, 0xb399c8, 0xfff9e6},
        {0xe9ad45, 0xb36138, 0xffe177}, {0xac8e89, 0x705978, 0xeaa591}
    };
    const auto &palette = pigments[static_cast<unsigned>(biome)];
    const Color base = rgb(palette[0]);
    const Color accent = rgb(palette[glaze < 0.0 ? 1 : 2]);
    glaze *= lerp(0.38, 1.0, smoothstep(8.5, 23.0, abs(x)));
    return Color(base.lerp(accent, std::min(abs(glaze), 0.92)), land);
}

} // namespace terrain
