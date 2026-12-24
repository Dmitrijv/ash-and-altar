#pragma once

#include <algorithm>
#include <cstdint>
#include <vector>

namespace ash {
inline void hearth_paths(const uint8_t *open, int count, int cols, int home,
		int32_t *parents, int32_t *distances) {
	std::fill_n(parents, count, -1);
	std::fill_n(distances, count, -1);
	parents[home] = home;
	distances[home] = 0;
	std::vector<int> queue;
	queue.reserve(count);
	queue.push_back(home);

	for (size_t head = 0; head < queue.size(); ++head) {
		const int here = queue[head];
		auto visit = [&](int next) {
			if (open[next] && parents[next] == -1) {
				parents[next] = here;
				distances[next] = distances[here] + 1;
				queue.push_back(next);
			}
		};
		// The formation scorer follows the first parent on tied detours.
		const int col = here % cols;
		if (col > 0) visit(here - 1);
		if (col + 1 < cols) visit(here + 1);
		if (here >= cols) visit(here - cols);
		if (here < count - cols) visit(here + cols);
	}
}
}
