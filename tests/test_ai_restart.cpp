// Exercise the actual transformed upstream function body in isolation.
// Stubs below record its hardware-side calls; this is not a guest audio test.
#include <cassert>
#include <chrono>
#include <cstdint>
#include <cstdio>

using HostClock = std::chrono::steady_clock;
static bool ai_dma_on = false;
static HostClock::time_point ai_wait_from{}, ai_dma_next{};
static std::chrono::nanoseconds ai_dma_period{3000000};
static unsigned writes = 0, blocks = 0;
static uint16_t last_value = 0;
static void store_write(uint32_t addr, uint32_t v, int size) {
    assert(addr == 0xCC005036 && size == 2);
    ++writes;
    last_value = static_cast<uint16_t>(v);
}
static void ai_dma_block() { ++blocks; }

#include "nitro-ai-restart-body.inc"

int main() {
    const auto old = HostClock::now() - std::chrono::seconds(1);
    const auto empty = HostClock::time_point{};
    // First start discards any stale deadline, plays once and schedules next block.
    ai_wait_from = old;
    const auto before = HostClock::now();
    ai_dma_write(0x8060);
    assert(ai_dma_on && ai_wait_from == empty);
    assert(writes == 1 && blocks == 1 && last_value == 0x8060);
    assert(ai_dma_next >= before + ai_dma_period);
    // Rewriting the enable bit while active must not reset patience or replay.
    ai_wait_from = old;
    const auto next = ai_dma_next;
    ai_dma_write(0x8040);
    assert(ai_dma_on && ai_wait_from == old);
    assert(writes == 1 && blocks == 1 && ai_dma_next == next);
    // Stop abandons the current wait without starting a block.
    ai_dma_write(0x0040);
    assert(!ai_dma_on && ai_wait_from == empty && blocks == 1 && writes == 1);
    ai_dma_write(0);
    assert(!ai_dma_on && ai_wait_from == empty && blocks == 1 && writes == 1);
    // Restart schedules a new session and cannot inherit the prior wait.
    ai_wait_from = old;
    ai_dma_write(0x8020);
    assert(ai_dma_on && ai_wait_from == empty && writes == 2 && blocks == 2);
    assert(last_value == 0x8020);
    puts("AI DMA transition regression passed");
}
