#include "ground.h"
#include "routes.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <algorithm>
#include <cmath>
#include <numeric>

using namespace godot;

class AshKernels : public RefCounted {
	GDCLASS(AshKernels, RefCounted)

	// Match Movement._length at the sight radius and on equal-distance targets.
	static double scaled_length(double dx, double dy, double scale) {
		if (!scale) return 0;
		const double a = dx / scale, b = dy / scale;
		return scale * std::sqrt(a * a + b * b);
	}

	static int64_t nearest_index(const PackedFloat64Array &positions, double x, double y, double radius) {
		const double *xy = positions.ptr();
		int64_t best = -1;
		const int64_t count = positions.size();
		for (int64_t i = 0; i + 1 < count; i += 2) {
			const double dx = std::abs(x - xy[i]);
			const double dy = std::abs(y - xy[i + 1]);
			const double scale = std::max(dx, dy);
			if (scale > radius) continue;
			const double distance = scaled_length(dx, dy, scale);
			if (distance <= radius) {
				best = i / 2;
				radius = distance;
			}
		}
		return best;
	}

	static PackedByteArray sight_mask(const PackedFloat64Array &sources, const PackedFloat64Array &positions) {
		const int64_t source_size = sources.size(), target_size = positions.size();
		ERR_FAIL_COND_V(source_size % 3 || target_size % 2, PackedByteArray());
		PackedByteArray result;
		ERR_FAIL_COND_V(result.resize(target_size / 2) != OK, PackedByteArray());
		const double *xyr = sources.ptr(), *xy = positions.ptr();
		uint8_t *seen = result.ptrw();
		for (int64_t i = 0; i < target_size; i += 2) {
			seen[i / 2] = 0;
			for (int64_t j = 0; j < source_size; j += 3) {
				const double radius = xyr[j + 2];
				const double dx = std::abs(xyr[j] - xy[i]);
				const double dy = std::abs(xyr[j + 1] - xy[i + 1]);
				const double scale = std::max(dx, dy);
				if (scale <= radius && scaled_length(dx, dy, scale) <= radius) {
					seen[i / 2] = 1;
					break;
				}
			}
		}
		return result;
	}

	static PackedInt32Array depth_order(const PackedFloat64Array &depths) {
		PackedInt32Array result;
		const int64_t count = depths.size();
		if (!count) return result;
		ERR_FAIL_COND_V(count > INT32_MAX || result.resize(count) != OK, PackedInt32Array());
		const double *y = depths.ptr();
		ERR_FAIL_COND_V(std::any_of(y, y + count, [](double v) { return std::isnan(v); }), PackedInt32Array());
		int32_t *order = result.ptrw();
		std::iota(order, order + count, 0);
		std::sort(order, order + count, [y](int32_t a, int32_t b) {
			return y[a] == y[b] ? a < b : y[a] < y[b];
		});
		return result;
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
		ClassDB::bind_static_method("AshKernels", D_METHOD("sight_mask", "sources", "positions"), &sight_mask);
		ClassDB::bind_static_method("AshKernels", D_METHOD("depth_order", "depths"), &depth_order);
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
