#pragma once

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2i.hpp>

namespace ash {
godot::Dictionary paint_ground(godot::Vector2i size, int64_t seed, const godot::String &region,
		const godot::PackedByteArray &tiles, const godot::PackedColorArray &palette);
}
