#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/surface_tool.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "terrain_surface.hpp"

namespace terrain {
using namespace godot;

// Une instance par tronçon. Les appels par rangée conservent l'ordre
// d'insertion du terrain et de la chaussée dans le SurfaceTool commun.
class TerrainPrototype : public RefCounted {
    GDCLASS(TerrainPrototype, RefCounted)

    Parameters params{};
    std::array<PackedVector3Array, Rows> points;
    bool ready = false;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("prepare", "biome", "start", "road_half_width",
                "drivable_half_width", "village", "bands", "jitter", "cache"),
                &TerrainPrototype::prepare);
        ClassDB::bind_method(D_METHOD("append_row", "surface", "row"), &TerrainPrototype::append_row);
    }

public:
    bool prepare(int biome, int start, double road_half_width, double drivable_half_width,
            const PackedVector4Array &village, const PackedFloat64Array &bands,
            const PackedFloat64Array &jitter, Dictionary cache) {
        ready = false;
        if (biome < 0 || biome > static_cast<int>(Biome::harbor) ||
                start < 72 || start > 648 || start % 72 != 0 ||
                bands.size() != Columns || jitter.size() != Columns || village.size() != 2) {
            return false;
        }
        params.biome = static_cast<Biome>(biome);
        params.start = start;
        params.road_half_width = road_half_width;
        params.drivable_half_width = drivable_half_width;
        for (int i = 0; i < 2; ++i) {
            const auto v = village[i];
            params.village[i] = {Vector2(v.x, v.y), v.z != 0, v.w != 0};
        }
        for (int i = 0; i < Rows; ++i) {
            points[i] = make_row(params, i, bands.ptr(), jitter.ptr());
            cache[double(start + i * Step)] = points[i];
        }
        ready = true;
        return true;
    }

    void append_row(const Ref<SurfaceTool> &surface, int row) const {
        ERR_FAIL_COND(!ready || surface.is_null() || row < 0 || row >= Rows - 1);
        terrain::append_row(**surface, params, row, points[row].ptr(), points[row + 1].ptr());
    }
};

static void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(TerrainPrototype);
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
