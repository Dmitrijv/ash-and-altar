#include "ground.h"

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/variant/variant.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

namespace {
constexpr int tile = 24;
constexpr int waterline = 128;
enum Cover { WATER = 1, MEADOW, SAND };

double draw(uint32_t &seed) {
	seed = seed * 1664525u + 1013904223u;
	return seed / 4294967296.0;
}

double lerp(double a, double b, double t) {
	return a + (b - a) * t;
}

// Keep the same float lattice and double interpolation as Ground._field, but
// retain only the two expanded scanlines needed by the current pixel row.
struct Field {
	int stride, scale, spacing;
	double offset;
	std::vector<float> grid;
	std::vector<double> top, bottom;
	int row = -1;
	double fraction = 0;

	Field(godot::Vector2i size, int scale, int stretch, uint32_t &seed,
			const uint8_t *tiles = nullptr, int kind = 0, bool extend = false) :
			scale(scale), spacing(scale * stretch), offset(tiles ? 0.5 : 0),
			top(size.x), bottom(size.x) {
		stride = 2 + (size.x + spacing - 1) / spacing;
		const int rows = 2 + (size.y + scale - 1) / scale;
		grid.resize(rows * stride);
		for (int y = 0; y < rows; ++y) {
			for (int x = 0; x < stride; ++x) {
				float &v = grid[y * stride + x];
				if (!tiles) {
					v = static_cast<float>(draw(seed));
				} else if (extend || (x && y && x < stride - 1 && y < rows - 1)) {
					const int col = std::clamp(x - 1, 0, stride - 3);
					const int line = std::clamp(y - 1, 0, rows - 3);
					v = tiles[line * (stride - 2) + col] == kind;
				}
			}
		}
	}

	void expand(std::vector<double> &line, int y) const {
		const float *base = grid.data() + y * stride;
		for (size_t x = 0; x < line.size(); ++x) {
			const double u = double(x) / spacing + offset;
			const int i = int(u);
			line[x] = lerp(base[i], base[i + 1], u - i);
		}
	}

	void advance(int y) {
		const double v = double(y) / scale + offset;
		fraction = v - int(v);
		if (row != int(v)) {
			row = int(v);
			if (row == 0) {
				expand(top, row);
			} else {
				top.swap(bottom);
			}
			expand(bottom, row + 1);
		}
	}

	double at(int x) const {
		return lerp(top[x], bottom[x], fraction);
	}
};

uint8_t mask_value(double level) {
	return static_cast<uint8_t>(std::round(float(level) * 255.0f));
}
} // namespace

godot::Dictionary ash::paint_ground(godot::Vector2i size, int64_t seed, const godot::String &region,
		const godot::PackedByteArray &tiles, const godot::PackedColorArray &palette) {
	const bool ash = region == "ashlands";
	const bool coast = region == "salt_coast";
	const bool drift = ash || region == "frostmere";
	const int w = size.x;
	const int64_t count = int64_t(w) * size.y;
	const int bank = coast ? 36 : 27;
	const int lake = bank + 6;
	const int shades = ash ? 1 : (coast ? 8 : 7);
	if (w <= 0 || size.y <= 0 || w % tile || size.y % tile || count > INT32_MAX / 4 ||
			tiles.size() != count / (tile * tile) || palette.size() != lake + shades) {
		return {};
	}

	godot::PackedByteArray rgba, mask, indices, depths;
	if (rgba.resize(count * 4) != godot::OK || mask.resize(count) != godot::OK ||
			indices.resize(count) != godot::OK || depths.resize(count) != godot::OK) {
		return {};
	}
	std::vector<uint32_t> colors;
	for (const godot::Color &c : palette) {
		colors.push_back(c.to_rgba32());
	}
	uint32_t rng = static_cast<uint32_t>(seed);
	Field broad(size, 119, 1, rng);
	Field medium(size, 39, drift ? 2 : 1, rng);
	Field fine(size, 8, drift ? 3 : 1, rng);
	Field shore(size, tile, 1, rng, tiles.ptr(), WATER, coast || region == "riverlands");
	Field cover(size, tile, 1, rng, tiles.ptr(), MEADOW);
	Field beach(size, tile, 1, rng, tiles.ptr(), SAND);

	uint8_t *out = rgba.ptrw(), *water_mask = mask.ptrw(), *index = indices.ptrw(), *depth = depths.ptrw();
	double jitter = 0;
	for (int y = 0; y < size.y; ++y) {
		broad.advance(y);
		medium.advance(y);
		fine.advance(y);
		shore.advance(y);
		cover.advance(y);
		if (coast) {
			beach.advance(y);
		}
		for (int x = 0; x < w; ++x) {
			if (x % 3 == 0) {
				jitter = draw(rng) - 0.5;
			}
			const int i = y * w + x;
			const double light = broad.at(x), patch = medium.at(x), edge = fine.at(x), water = shore.at(x);
			const int d = int(std::floor(tile * (water - 0.5) + 4 * (patch - 0.5) + 3 * (edge - 0.5) + jitter + 0.5));
			depth[i] = uint8_t(d + waterline);
			index[i] = 0;
			water_mask[i] = 0;
			uint32_t color;
			if (d < -2) {
				const double amount = cover.at(x);
				int shade, offset;
				if (ash) {
					const double dust = patch * 0.43 + edge * 0.57 + jitter * 0.12 - amount * 0.46;
					shade = int(std::floor(light * 4 + patch * 3 + edge * 2 + jitter * 0.75 - amount * 0.95));
					offset = dust < 0.14 ? 18 : (dust < 0.38 ? 9 : 0);
				} else {
					shade = int(std::floor(light * 5 + patch * 2.5 + edge * 2 + jitter));
					offset = patch * 0.6 + edge * 0.4 + jitter * 0.16 < 0.42 ? 9 : 0;
					if (amount + patch * 0.35 + edge * 0.3 + jitter * 0.13 > 0.85) {
						offset = 18;
					}
					if (coast && beach.at(x) + water + 0.36 * edge + 0.25 * patch + jitter * 0.14 > 0.72) {
						offset = 27;
						shade = int(std::floor(light * 2 + patch * 3 + edge * 2 + jitter + 1.0 - 6 * water));
					}
				}
				index[i] = uint8_t(offset + std::clamp(shade, 0, 8));
				color = colors[index[i]];
			} else if (coast) {
				if (d <= 0) {
					color = colors[27 + (d < 0)];
				} else {
					const int shade = int(light * 2 + patch * 1.6 + edge + jitter * 0.35);
					color = colors[lake + std::clamp(std::max(shade, 8 - d), 0, 7)];
					water_mask[i] = mask_value(0.5 + std::min(d, 12) / 24.0);
				}
			} else if (d <= 0) {
				color = colors[bank + d + 2];
			} else if (y >= 4 && depth[i - w * 4] <= waterline) {
				color = colors[bank + (depth[i - w * 2] <= waterline ? 3 : 4)];
			} else if (y >= 7 && depth[i - w * 7] <= waterline) {
				color = colors[bank + 5];
				if (ash) {
					water_mask[i] = mask_value(0.6);
				}
			} else if (ash) {
				water_mask[i] = mask_value(0.75 + std::min(d, 12) / 48.0);
				color = colors[lake];
			} else {
				water_mask[i] = 255;
				const int shade = int(2.2 * light + 1.4 * patch + edge + jitter * 0.3 + 0.5);
				color = colors[lake + (d < 4 ? 7 - d : shade)];
			}
			if (ash && water > 0.0 && d > -11 && d <= 0) {
				water_mask[i] = mask_value((d + 11) * 0.045);
			}
			*out++ = uint8_t(color >> 24);
			*out++ = uint8_t(color >> 16);
			*out++ = uint8_t(color >> 8);
			*out++ = uint8_t(color);
		}
	}
	godot::Dictionary result;
	result["rgba"] = rgba;
	result["mask"] = mask;
	result["indices"] = indices;
	result["depth"] = depths;
	result["rng"] = int64_t(rng);
	return result;
}
