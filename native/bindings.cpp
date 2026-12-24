#include "ground.h"
#include "routes.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <cmath>

using namespace godot;

class AshKernels : public RefCounted {
	GDCLASS(AshKernels, RefCounted)

	static int64_t nearest_index(const PackedFloat64Array &positions, double x, double y, double radius) {
		const double *xy = positions.ptr();
		int64_t best = -1;
		const int64_t count = positions.size();
		for (int64_t i = 0; i + 1 < count; i += 2) {
			const double dx = std::abs(x - xy[i]);
			const double dy = std::abs(y - xy[i + 1]);
			const double scale = std::max(dx, dy);
			if (scale > radius) continue;
			// Match Movement._length, including rounding and last-in-order ties.
			double distance = 0;
			if (scale > 0) {
				const double a = dx / scale, b = dy / scale;
				distance = scale * std::sqrt(a * a + b * b);
			}
			if (distance <= radius) {
				best = i / 2;
				radius = distance;
			}
		}
		return best;
	}

	static Dictionary hearth_paths(const PackedByteArray &open, int64_t cols, int64_t home) {
		const int64_t count = open.size();
		ERR_FAIL_COND_V(cols <= 0 || count % cols || count > INT32_MAX || home < 0 || home >= count, Dictionary());
		PackedInt32Array parents, distances;
		ERR_FAIL_COND_V(parents.resize(count) != OK || distances.resize(count) != OK, Dictionary());
		ash::hearth_paths(open.ptr(), int(count), int(cols), int(home), parents.ptrw(), distances.ptrw());
		Dictionary result;
		result["parents"] = parents;
		result["distances"] = distances;
		return result;
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_static_method("AshKernels", D_METHOD("nearest_index", "positions", "x", "y", "radius"), &nearest_index);
		ClassDB::bind_static_method("AshKernels", D_METHOD("hearth_paths", "open", "cols", "home"), &hearth_paths);
		ClassDB::bind_static_method("AshKernels", D_METHOD("paint_ground", "size", "seed", "region", "tiles", "palette"), &ash::paint_ground);
	}
};

extern "C" GDExtensionBool GDE_EXPORT ash_kernels_init(GDExtensionInterfaceGetProcAddress get_proc,
		GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
	GDExtensionBinding::InitObject init(get_proc, library, initialization);
	init.register_initializer([](ModuleInitializationLevel level) {
		if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
			GDREGISTER_CLASS(AshKernels);
		}
	});
	init.register_terminator([](ModuleInitializationLevel) {});
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
