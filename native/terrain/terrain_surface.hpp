#pragma once

#include "grid.hpp"
#include <godot_cpp/classes/surface_tool.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <algorithm>
#include <cmath>
#include <cstdint>

namespace terrain {
namespace detail {

using godot::Color;
using godot::SurfaceTool;
using godot::Vector2;
using godot::Vector3;

// Même nuance et même orientation du pinceau que dans oil_pigment.gd.
// Le tirage dépend des trois positions, y compris après découpe du rivage.
inline void paint(const Vector3 (&p)[3], Color base, Color (&colors)[3], Vector2 (&brush)[3]) {
    const uint32_t seed = godot::Variant(p[0] + p[1] + p[2]).hash();
    const Vector3 edges[] = {p[1] - p[0], p[2] - p[1], p[0] - p[2]};
    const Vector3 light_dir(-0.74f, 0.51f, 0.44f);
    const Vector3 distances(0, edges[0].dot(light_dir), (-edges[2]).dot(light_dir));
    const double low = std::min({0.f, distances.y, distances.z});
    const double high = std::max({0.f, distances.y, distances.z});
    Vector3 ramp(0, 0.5f, 1);
    if (high - low > 0.0001) {
        ramp = (distances - Vector3(low, low, low)) / static_cast<float>(high - low);
    }

    const double hue_offset = ((seed >> 8) & 255) / 127.5 - 1.0;
    const double value_offset = ((seed >> 16) & 255) / 127.5 - 1.0;
    double hue = base.get_h() + 0.024 * hue_offset;
    hue -= std::floor(hue);
    const double sat = base.get_s();
    const double brightness = base.get_v();
    const double value = std::min(1.0, brightness * (1.0 + 0.096 * value_offset));
    const double accent = smoothstep(0.48, 0.82, sat) * smoothstep(0.42, 0.70, brightness);
    const double fade = (0.045 + 0.013 * accent) * smoothstep(0.02, 0.22, sat);
    const double light = std::min(value, 0.012 + 0.050 * brightness + 0.026 * accent);
    const Color shade = Color::from_hsv(hue, std::min(1.0, sat + fade), value - light, 0.72f);
    const Color lit = Color::from_hsv(hue, std::max(0.0, sat - fade), std::min(1.0, value + light), 0.72f);
    for (int i = 0; i < 3; ++i) {
        colors[i] = shade.lerp(lit, ramp[i]);
    }

    int start = 0;
    for (int i = 1; i < 3; ++i) {
        if (edges[i].length_squared() > edges[start].length_squared()) {
            start = i;
        }
    }
    const Vector3 edge = edges[start];
    const Vector3 across = -edges[(start + 2) % 3];
    const double length_squared = edge.length_squared();
    const double projected = length_squared > 0 ? std::clamp(across.dot(edge) / length_squared, 0.0, 1.0) : 0.5;
    const int swatch = (seed & 3) * 2;
    const bool mirrored = (seed & 4) != 0;
    brush[start] = Vector2(swatch + mirrored, 0);
    brush[(start + 1) % 3] = Vector2(swatch + !mirrored, 0);
    brush[(start + 2) % 3] = Vector2(swatch + (mirrored ? 1.0 - projected : projected), 1);
}

// UV.y mesure la largeur des vagues et UV2.x sélectionne le profil du shader.
struct Water {
    float width;
    float profile;
};

inline Water water_settings(Biome biome, const Transition &transition) {
    switch (biome) {
        case Biome::harbor: return {3.75f, 5};
        case Biome::salines: return {1.3f, 3};
        case Biome::geode: return {2.3f, 2};
        case Biome::caldera: return {1.6f, 1};
        case Biome::flowers: return {1.2f, 0};
        case Biome::mesa: return {2.8f, 0};
        case Biome::desert: return {2.5f, 0};
        case Biome::beach: return {5.5f, 0};
        // Hors raccord, le tablier ne rencontre jamais de rive.
        case Biome::bridge: return {transition ? 5.5f : 0.f, 0};
        default: return {0, 0};
    }
}

inline bool soft_shoulders(Biome biome) {
    switch (biome) {
        case Biome::hills:
        case Biome::flowers:
        case Biome::forest:
        case Biome::mesa:
        case Biome::desert:
        case Biome::beach:
        case Biome::snow:
        case Biome::canyon: return true;
        default: return false;
    }
}

class TerrainSpan {
    // arcade/median.gd : les routes à trois et cinq voies convergent vers
    // les mêmes deux branches, puis retrouvent leur largeur d'origine.
    static constexpr double MedianOuterEdge = LaneWidth + 2.0 * LaneWidth;
    static constexpr double MedianDrivableEdge = MedianOuterEdge + 0.5 * LaneWidth;

    SurfaceTool &out;
    const Parameters &params;
    const Span &span;
    const Biome biome;
    const Water water;
    const double level;
    const bool soft;
    const double drivable_edge;

    // Même règle que TerrainGrid.water_height(). Le niveau de la mer sous
    // le pont reste fixe. Les autres eaux remontent au sol à la borne.
    double water_height(Vector3 point) const {
        const auto &transition = params.transition;
        if (!transition || biome == Biome::bridge) {
            return level + GroundY;
        }
        const double z = double(params.start) - point.z;
        // La position locale stockée en float peut tomber de l'autre côté
        // de la borne, y compris pour un sommet de la rangée de raccord.
        if ((z < transition.marker ? transition.before : transition.after) != biome) {
            return GroundY;
        }
        return level * transition.relief(z) + GroundY;
    }

    Vector2 coordinates(Vector3 p) const {
        const double z = double(params.start) - p.z;
        return Vector2(base_offset(p.x - road_x(z), params), z);
    }

    float distance(Vector3 p) const {
        const Vector2 coords = coordinates(p);
        return std::max(0.0, shore_distance(biome, coords.x, coords.y,
                params.giant_center, params.transition));
    }

    Color tint(Vector2 center, Vector3 normal, double fleck, bool wet) const {
        if (wet) {
            return surface(biome, center.x, center.y, normal, fleck, true, params.giant_center);
        }
        return ground_color(biome, center.x, center.y, params.transition,
                normal, fleck, params.giant_center);
    }

    Color village_tint(Color base, Vector2 center, double fleck) const {
        const VillageSide &plan = params.village[center.x > 0 ? 1 : 0];
        const double offset = std::abs(center.x) - (1.5 * LaneWidth + LaneWidth);
        const double local = double(center.y) - params.start;
        const double weight = params.transition ? params.transition.relief(center.y) : 1.0;
        const bool path = plan.has_path && std::abs(local - 32.0) < 3.65 + 1.7;
        if (offset > plan.field.x && offset < plan.field.y && !path) {
            return base.lerp(rgb(0xaa8d57), weight * (0.76 - 0.19 * fleck));
        }
        if (plan.farmyard && offset > 3.8 && offset < plan.field.x && local > 35.4 && local < 68.5) {
            return base.lerp(rgb(0xb2a288), weight * (0.84 - 0.23 * fleck));
        }
        return base;
    }

    double shoulder_fraction(Vector3 point) const {
        const double z = double(params.start) - point.z;
        // Comme median_rows.get(z, 0.0), un sommet décalé ne consulte pas
        // la séparation d'une rangée voisine.
        const double split = z == span.from ? span.near_split : z == span.to ? span.far_split : 0.0;
        const double edge = lerp(params.road_half_width, MedianOuterEdge, split);
        return (std::abs(point.x - road_x(z)) - edge) / LaneWidth;
    }

    void emit(Vector3 a, Vector3 b, Vector3 c, Vector3 normal, Color color,
            Vector2 center, Vector3 shore) const {
        Vector3 p[] = {a, b, c};
        if (color.a < 0.4) {
            out.set_normal(Vector3(0, 1, 0));
            const bool sea = biome == Biome::salines && std::abs(center.x) >= 120.0;
            out.set_uv2(Vector2(sea ? 4 : water.profile, 0));
            out.set_color(color);
            for (int i = 0; i < 3; ++i) {
                out.set_uv(Vector2(shore[i], water.width));
                p[i].y = water_height(p[i]);
                out.add_vertex(p[i]);
            }
            return;
        }
        out.set_normal(normal);
        const bool shoulder = soft && std::abs(center.x) < drivable_edge + Step;
        double snow = 0.0;
        if (shoulder) {
            snow = params.transition ? params.transition.snow_cover(center.x, center.y)
                                     : double(biome == Biome::snow);
        } else {
            out.set_uv(Vector2());
        }
        Color colors[3];
        Vector2 brush[3];
        paint(p, color, colors, brush);
        for (int i = 0; i < 3; ++i) {
            if (shoulder) {
                out.set_uv(Vector2(shoulder_fraction(p[i]), 11.0 + snow));
            }
            out.set_uv2(brush[i]);
            out.set_color(colors[i]);
            out.add_vertex(p[i]);
        }
    }

    // a est l’unique sommet du côté opposé. Conserver l’ordre des trois
    // triangles et la précision de Vector3, car la peinture en dépend.
    void split(Vector3 a, Vector3 b, Vector3 c, Vector3 depths, Vector2 center,
            Vector3 normal, double fleck) const {
        const double da = depths.x;
        Vector3 ab = a.lerp(b, da / (da - depths.y));
        Vector3 ac = a.lerp(c, da / (da - depths.z));
        if (params.transition) {
            // Partager les deux sommets de coupe, même sur une rive en pente.
            ab.y = water_height(ab);
            ac.y = water_height(ac);
        }
        const bool wet = da > 0.0;
        const Color inner = tint(center, normal, fleck, wet);
        const Color outer = tint(center, normal, fleck, !wet);
        Vector3 inner_shore, outer_shore;
        if (wet) {
            inner_shore.x = distance(a);
        } else {
            outer_shore.y = distance(b);
            outer_shore.z = distance(c);
        }
        emit(a, ab, ac, normal, inner, center, inner_shore);
        emit(ab, b, c, normal, outer, center, outer_shore);
        emit(ab, c, ac, normal, outer, center, Vector3(0, outer_shore.z, 0));
    }

public:
    TerrainSpan(SurfaceTool &surface, const Parameters &input, const Span &limits)
        : out(surface), params(input), span(limits), biome(input.biome),
          water(water_settings(biome, params.transition)), level(water_level(biome)),
          soft(soft_shoulders(biome)),
          drivable_edge(span.median ? MedianDrivableEdge : params.drivable_half_width) {}

    void face(Vector3 a, Vector3 b, Vector3 c, double fleck) const {
        const Vector2 center = coordinates((a + b + c) / 3.0f);
        const Vector3 normal = (c - a).cross(b - a).normalized();
        bool wet = biome == Biome::bridge;
        Vector3 shore;
        if (water.width > 0) {
            const double da = water_height(a) - a.y;
            const double db = water_height(b) - b.y;
            const double dc = water_height(c) - c.y;
            wet = da > 0;
            if (wet != (db > 0) || wet != (dc > 0)) {
                if (wet == (db > 0)) {
                    split(c, a, b, Vector3(dc, da, db), center, normal, fleck);
                } else if (wet == (dc > 0)) {
                    split(b, c, a, Vector3(db, dc, da), center, normal, fleck);
                } else {
                    split(a, b, c, Vector3(da, db, dc), center, normal, fleck);
                }
                return;
            }
            if (wet) {
                shore = Vector3(distance(a), distance(b), distance(c));
            }
        }
        Color color = tint(center, normal, fleck, wet);
        if (biome == Biome::village) {
            color = village_tint(color, center, fleck);
        }
        emit(a, b, c, normal, color, center, shore);
    }
};

} // namespace detail

inline void append_span(godot::SurfaceTool &surface, const Parameters &params, const Span &span,
        const godot::Vector3 *near_row, const godot::Vector3 *far_row) {
    const detail::TerrainSpan output(surface, params, span);
    const int seed = static_cast<int>(std::floor(span.from));
    for (int i = 0; i < Columns - 1; ++i) {
        const auto &a = near_row[i], &b = near_row[i + 1];
        const auto &c = far_row[i + 1], &d = far_row[i];
        const double fleck = sample(i, seed, 701);
        if (sample(i, seed, 979) > 0.5) {
            output.face(a, d, b, fleck);
            output.face(b, d, c, 1.0 - fleck);
        } else {
            output.face(a, c, b, fleck);
            output.face(a, d, c, 1.0 - fleck);
        }
    }
}

} // namespace terrain
