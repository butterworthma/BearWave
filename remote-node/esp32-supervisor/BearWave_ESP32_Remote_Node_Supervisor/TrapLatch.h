#pragma once

// Both inputs share the existing single BearWave TRAP event.
enum class TrapState : unsigned char { Armed, Pending, Reported };

// One-way latch until an explicit TRAP or ALL delivery acknowledgement.
constexpr TrapState sampleTrap(TrapState state, bool closed) {
  return state == TrapState::Pending ? state :
         !closed ? TrapState::Armed :
         state == TrapState::Reported ? state : TrapState::Pending;
}

constexpr TrapState acknowledgeTrap(TrapState state, bool closed) {
  return state != TrapState::Pending ? state :
         closed ? TrapState::Reported : TrapState::Armed;
}

namespace trap_checks {
using S = TrapState;
constexpr S wake = sampleTrap(S::Armed, true);
constexpr S released = sampleTrap(wake, false);
constexpr S heldAck = acknowledgeTrap(wake, true);
static_assert(sampleTrap(S::Armed, false) == S::Armed, "No alarm on clear timer wake");
static_assert(wake == S::Pending, "Trap wake must latch");
static_assert(released == S::Pending, "Early release must survive");
static_assert(sampleTrap(released, false) == S::Pending, "Repeated reads must preserve alarm");
static_assert(acknowledgeTrap(released, false) == S::Armed, "ACK after release must rearm");
static_assert(heldAck == S::Reported, "Held contact must be suppressed after ACK");
static_assert(sampleTrap(heldAck, true) == S::Reported, "No duplicate while held");
static_assert(sampleTrap(heldAck, false) == S::Armed, "Release after ACK must rearm");
static_assert(sampleTrap(sampleTrap(heldAck, false), true) == S::Pending, "Next closure must latch");
static_assert(acknowledgeTrap(S::Armed, true) == S::Armed, "Stale ACK must not suppress a new input");
}
