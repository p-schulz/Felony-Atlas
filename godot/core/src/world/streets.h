// Ways along the streets, for the map and for whoever wants to be ahead of a driver: the lanes and
// connectors of the traffic graph, quickest first. Against the direction of travel costs four times
// as much, so that a map cut off at its border never leaves a street without a way.
#pragma once
#include "../traffic/graph.h"
#include "nav_grid.h"

namespace osmcore {

class Streets {
public:
	struct Spot { double x = 0, y = 0, h = 0, yaw = 0; bool ok = false; };
	// Points from a to b, both ends included; empty when there is no street near one of them.
	std::vector<NavPoint> route(const TrafficGraph &g, double ax, double ay, double bx, double by, bool au = false, bool bu = false) const;      // au, bu: an end is in a tunnel
	// The same on foot: pavements, paths, crossings. Empty when it is not connected.
	std::vector<NavPoint> walk(const TrafficGraph &g, double ax, double ay, double bx, double by) const;
	// Where someone is after `dist` metres who drives on from here as straight as the streets allow.
	Spot ahead(const TrafficGraph &g, double x, double y, double yaw, double dist) const;

private:
	struct On { int path; double s, d, x, y; };
	static bool road(const Path &p) { return (p.kind == Path::Lane || p.kind == Path::Conn) && p.pts.size() >= 6; }
	static On project(const Path &p, double x, double y);
	std::vector<On> around(const TrafficGraph &g, double x, double y, double slack, size_t most, bool under) const;
	std::vector<NavPoint> route(const TrafficGraph &g, double ax, double ay, double bx, double by, bool au, bool bu, double slack, size_t most) const;
};

} // namespace osmcore
