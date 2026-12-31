// Clips of people walking, running and waiting, animated by hand, on our joints (tools/build-motions.py). The pose that
// comes out of them is the lowest layer: what hands hold and where eyes look goes on top (pose_of in ragdoll.cpp).
#pragma once
#include "ragdoll.h"

namespace osmcore {

// One moment, at size 1 and in the frame of Skeleton. Side first where there are two.
struct Moment {
	V3 mid;                                     // between the hips; x and y around where they stand
	V3 spine;                                   // from there to between the shoulders
	V3 hip, shoulder;                           // from the middle to the left one
	V3 head;                                    // from between the shoulders
	V3 foot[2], knee[2];                        // where the ankles are, which way the knees point
	V3 upper[2], fore[2];                       // shoulder to elbow, elbow to hand
	V3 sole[2];
	double toe[2], look, nod;                   // as in Skeleton, seen from the shoulders
	V3 palm[2];                                 // which way the palms face
	double curl[2];
};
enum Clip { STROLL, FORMAL, JOG, SPRINT, IDLE,
	// What Person::deed can be; the scripts have the same numbers (scripts/player/deeds.gd).
	TALK, ARMS, NO, YES, PHONE, RAIL, DANCE, FIX, SEATED, SEAT_TALK, SIT_DOWN, SIT_UP, JAB, CROSS, THROW, HIT_CHEST, HIT_HEAD, PICK_UP, GATHER, USE, RELOAD, OPEN, EAT, ROLL, CLIMB, CLIPS };
// at: 0 .. 1 through the clip and round again. Walking, the left heel comes down at 0, the right one at 0.5.
// once: from its first moment to its last one, not round.
Moment moment(Clip clip, double at, bool once = false);
Moment mix(const Moment &a, const Moment &b, double k);

} // namespace osmcore
