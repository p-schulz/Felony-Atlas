// Small JSON reader for the map packages. Arrays that hold only numbers are kept as flat
// vectors of doubles: a traffic graph is mostly those, and a node per number would cost
// several times the memory.
#pragma once
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace osmcore {

class Json {
public:
	enum Type { Null, Bool, Number, String, Array, Numbers, Object };
	Type type = Null;
	double num = 0;                    // Number, Bool
	std::string str;
	std::vector<double> nums;          // Numbers
	std::vector<Json> items;           // Array
	std::vector<std::pair<std::string, Json>> members;

	// Throws nothing: on a syntax error `ok` turns false and the result is Null.
	static Json parse(std::string_view text, bool *ok = nullptr);

	bool is_null() const { return type == Null; }
	const Json &operator[](std::string_view key) const;
	bool has(std::string_view key) const { return !(*this)[key].is_null(); }
	double number(double fallback = 0) const { return type == Number || type == Bool ? num : fallback; }
	int integer(int fallback = 0) const { return int(number(fallback)); }
	bool truthy() const { return type == Number || type == Bool ? num != 0 : type == String ? !str.empty() : type != Null; }
	size_t size() const { return type == Numbers ? nums.size() : items.size(); }
	const std::vector<double> &numbers() const { return nums; }
	std::vector<float> floats() const { return std::vector<float>(nums.begin(), nums.end()); }
	std::vector<int> ints() const { return std::vector<int>(nums.begin(), nums.end()); }
};

} // namespace osmcore
