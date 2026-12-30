#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/surface_tool.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "terrain_surface.hpp"

namespace terrain {
using namespace godot;

// Le jeu conserve le calendrier des rencontres, les caches de rangées et le
// budget de préparation. Une instance native ne possède aucun nœud du jeu.
class BusTerrain : public RefCounted {
    GDCLASS(BusTerrain, RefCounted)

    Parameters params{};
    PackedFloat64Array bands, jitter;
    bool ready = false;

    static bool valid(int id) {
        return id >= 0 && id <= static_cast<int>(Biome::harbor);
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("prepare", "start", "road_half_width", "drivable_half_width",
                "village", "bands", "jitter", "marker", "before", "after", "giant_center"), &BusTerrain::prepare);
        ClassDB::bind_method(D_METHOD("row", "biome", "z", "plaza"), &BusTerrain::row);
        ClassDB::bind_method(D_METHOD("append_span", "surface", "biome", "from", "to", "near_points",
                "far_points", "near_split", "far_split", "median"), &BusTerrain::append_span);
    }

public:
    bool prepare(int64_t start, double road_half_width, double drivable_half_width,
            const PackedVector4Array &village, const PackedFloat64Array &positions,
            const PackedFloat64Array &amplitudes, double marker, int before, int after, double giant_center) {
        ready = false;
        if (!valid(before) || !valid(after) || positions.size() != Columns ||
                amplitudes.size() != Columns || village.size() != 2) {
            return false;
        }
        params.start = start;
        params.road_half_width = road_half_width;
        params.drivable_half_width = drivable_half_width;
        params.transition.marker = marker;
        params.transition.before = static_cast<Biome>(before);
        params.transition.after = static_cast<Biome>(after);
        params.giant_center = giant_center;
        for (int i = 0; i < 2; ++i) {
            const auto v = village[i];
            params.village[i] = {Vector2(v.x, v.y), v.z != 0, v.w != 0};
        }
        bands = positions;
        jitter = amplitudes;
        ready = true;
        return true;
    }

    PackedVector3Array row(int biome, double z, double plaza) {
        ERR_FAIL_COND_V(!ready || !valid(biome) || !std::isfinite(z), PackedVector3Array());
        params.biome = static_cast<Biome>(biome);
        return make_row(params, z, plaza, bands.ptr(), jitter.ptr());
    }

    void append_span(const Ref<SurfaceTool> &surface, int biome, double from, double to,
            const PackedVector3Array &near_points, const PackedVector3Array &far_points,
            double near_split, double far_split, bool median) {
        ERR_FAIL_COND(!ready || !valid(biome) || surface.is_null() || near_points.size() != Columns ||
                far_points.size() != Columns || !std::isfinite(from) || !std::isfinite(to));
        params.biome = static_cast<Biome>(biome);
        const Span span{from, to, near_split, far_split, median};
        terrain::append_span(**surface, params, span, near_points.ptr(), far_points.ptr());
    }
};

static void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(BusTerrain);
    }
}
} // namespace terrain

extern "C" GDExtensionBool GDE_EXPORT terrain_init(GDExtensionInterfaceGetProcAddress get_proc,
        GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
    godot::GDExtensionBinding::InitObject init(get_proc, library, initialization);
    init.register_initializer(terrain::initialize);
    init.set_minimum_library_initialization_level(godot::MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
