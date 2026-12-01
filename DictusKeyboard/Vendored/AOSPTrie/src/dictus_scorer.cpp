// AOSP-inspired trie engine for Dictus. Apache 2.0.
#include "dictus_scorer.h"
#include "dictus_trie.h"
#include "dictus_trie_format.h"
#include "dictus_proximity.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace dictus {

// --- Accent cost table ---

AccentCostTable::AccentCostTable() {
    reset();
}

void AccentCostTable::reset() {
    for (int i = 0; i < SUBSTITUTION_SLOT_COUNT; i++) {
        for (int j = 0; j < SUBSTITUTION_SLOT_COUNT; j++) {
            costs_[i][j] = (i == j) ? 0.0f : -1.0f;
        }
    }
}

bool AccentCostTable::setPairs(const uint16_t* from, const uint16_t* to,
                               const float* costs, int count) {
    if (!from || !to || !costs || count <= 0) return false;

    reset();

    for (int i = 0; i < count; i++) {
        int row = substitutionSlot(from[i]);
        int column = substitutionSlot(to[i]);
        if (row < 0 || column < 0) continue;
        costs_[row][column] = costs[i];
    }
    return true;
}

float AccentCostTable::cost(uint16_t from, uint16_t to) const {
    // A character is free to substitute for itself even when it has no slot -- the
    // contract this table inherited from the accentCost() it replaced. The scorer never
    // asks (it only substitutes differing characters), but keeping it makes the answer
    // for every pair identical to the pre-#321 one outside the umlauts.
    if (from == to) return 0.0f;

    int row = substitutionSlot(from);
    int column = substitutionSlot(to);
    if (row < 0 || column < 0) return -1.0f;
    return costs_[row][column];
}

// --- UTF-16 to UTF-8 ---

static void utf16ToUtf8(const uint16_t* src, int srcLen, char* dst, int dstSize) {
    int j = 0;
    for (int i = 0; i < srcLen && j < dstSize - 1; i++) {
        uint16_t c = src[i];
        if (c < 0x80) {
            dst[j++] = static_cast<char>(c);
        } else if (c < 0x800) {
            if (j + 2 > dstSize - 1) break;
            dst[j++] = static_cast<char>(0xC0 | (c >> 6));
            dst[j++] = static_cast<char>(0x80 | (c & 0x3F));
        } else {
            if (j + 3 > dstSize - 1) break;
            dst[j++] = static_cast<char>(0xE0 | (c >> 12));
            dst[j++] = static_cast<char>(0x80 | ((c >> 6) & 0x3F));
            dst[j++] = static_cast<char>(0x80 | (c & 0x3F));
        }
    }
    dst[j] = '\0';
}

// --- Scorer ---

// What two swapped letters cost among other edits: the swap the scorer has always charged.
static const float kSwapCost = 0.7f;

Scorer::Scorer() : proximityMap_(nullptr), accentCostTable_(nullptr), transpositionCost_(kSwapCost) {}

void Scorer::setProximityMap(const ProximityMap* map) {
    proximityMap_ = map;
}

void Scorer::setAccentCostTable(const AccentCostTable* table) {
    accentCostTable_ = table;
}

bool Scorer::setTranspositionCost(float cost) {
    if (!std::isfinite(cost) || cost < 0.0f) return false;
    transpositionCost_ = cost;
    return true;
}

// Compute node byte size for sibling iteration.
static uint32_t computeNodeSize(const TrieNode& node) {
    uint32_t sz = 1; // flags
    if (node.flags & FLAG_MULTI_CHAR) sz += 1;
    sz += node.charCount * 2;
    if (node.flags & FLAG_TERMINAL) sz += 2;
    int ptrSize = childrenPtrSize(node.flags);
    if (ptrSize > 0) sz += 1 + ptrSize;
    return sz;
}

// Insert candidate maintaining sorted order (descending by score).
// The traversal reaches the same word along several edit paths ("boue" reaches "bone" by
// one substitution and again by a deletion plus an insertion), so a word keeps only its
// cheapest path: a duplicate would take a slot from a different word (#993).
static void insertCandidate(std::vector<Candidate>& results, const Candidate& c, int maxResults) {
    for (auto existing = results.begin(); existing != results.end(); ++existing) {
        if (std::strcmp(existing->word, c.word) != 0) continue;
        if (existing->score >= c.score) return;
        results.erase(existing);
        break;
    }
    auto it = std::lower_bound(results.begin(), results.end(), c,
        [](const Candidate& a, const Candidate& b) { return a.score > b.score; });
    if (static_cast<int>(results.size()) >= maxResults && it == results.end()) return;
    results.insert(it, c);
    if (static_cast<int>(results.size()) > maxResults) results.pop_back();
}

// The costs the traversal consults, bundled so the recursion carries one parameter
// instead of three.
struct CostModel {
    const ProximityMap* proximity;
    const AccentCostTable* accents;
    // A word exactly one swap away (#1110); a swap among other edits costs kSwapCost.
    float loneTransposition;
};

// Get substitution cost between two characters.
// Accent relation first: an accent slip is cheaper than any keyboard near miss, and on a
// layout where the accented key exists it would otherwise be scored by geometry alone.
static float substitutionCost(uint16_t from, uint16_t to, const CostModel& costs) {
    if (costs.accents) {
        float ac = costs.accents->cost(from, to);
        if (ac >= 0.0f) return ac;
    }
    if (costs.proximity) return std::max(0.2f, costs.proximity->cost(from, to));
    return 1.0f;
}

// Recursive search: explore all edit operations at each trie node.
// This function processes one trie node's characters against input,
// then recurses into children.
static void searchRecursive(const Trie& trie,
                            const TrieNode& node,
                            const uint16_t* input, int inputLen, int inputPos,
                            uint16_t* wordBuf, int wordLen,
                            float cost, float maxEditDist,
                            std::vector<Candidate>& results, int maxResults,
                            const CostModel& costs,
                            int nodeCharPos,
                            int edits, bool swapped) {
    if (cost > maxEditDist) return;

    // We process characters of this node one at a time (nodeCharPos tracks position).
    // For patricia nodes with multiple chars, we must match/edit each char.

    if (nodeCharPos < node.charCount) {
        uint16_t trieChar;
        std::memcpy(&trieChar, &node.chars[nodeCharPos], 2);

        // 1. MATCH: input char == trie char
        if (inputPos < inputLen && input[inputPos] == trieChar) {
            wordBuf[wordLen] = trieChar;
            searchRecursive(trie, node, input, inputLen, inputPos + 1,
                            wordBuf, wordLen + 1, cost, maxEditDist,
                            results, maxResults, costs, nodeCharPos + 1, edits, swapped);
        }

        // 2. SUBSTITUTION: input char != trie char
        if (inputPos < inputLen && input[inputPos] != trieChar) {
            float sc = substitutionCost(input[inputPos], trieChar, costs);
            if (cost + sc <= maxEditDist) {
                wordBuf[wordLen] = trieChar;
                searchRecursive(trie, node, input, inputLen, inputPos + 1,
                                wordBuf, wordLen + 1, cost + sc, maxEditDist,
                                results, maxResults, costs, nodeCharPos + 1, edits + 1, swapped);
            }
        }

        // 3. INSERTION: extra char in input (skip input char, stay on trie)
        if (inputPos < inputLen) {
            float ic = 1.0f;
            if (cost + ic <= maxEditDist) {
                searchRecursive(trie, node, input, inputLen, inputPos + 1,
                                wordBuf, wordLen, cost + ic, maxEditDist,
                                results, maxResults, costs, nodeCharPos, edits + 1, swapped);
            }
        }

        // 4. DELETION: missing char in input (advance trie, skip input)
        {
            float dc = 1.0f;
            if (cost + dc <= maxEditDist) {
                wordBuf[wordLen] = trieChar;
                searchRecursive(trie, node, input, inputLen, inputPos,
                                wordBuf, wordLen + 1, cost + dc, maxEditDist,
                                results, maxResults, costs, nodeCharPos + 1, edits + 1, swapped);
            }
        }

        // 5. TRANSPOSITION: swap of adjacent chars in input.
        // The second character is the next one of this node, or, when this is the node's
        // last character, the first one of a child. Most nodes hold one character, so
        // without the child case a swap almost never matched: "poeple" paid two
        // substitutions for "people" and lost to "purple" (#993). The search charges
        // kSwapCost; a word reached by this swap alone is charged the installed cost when
        // it is recorded below (#1110).
        const float tc = kSwapCost;
        if (inputPos + 1 < inputLen && input[inputPos + 1] == trieChar
            && input[inputPos] != trieChar && cost + tc <= maxEditDist) {
            wordBuf[wordLen] = trieChar;
            wordBuf[wordLen + 1] = input[inputPos];
            if (nodeCharPos + 1 < node.charCount) {
                uint16_t nextTrieChar;
                std::memcpy(&nextTrieChar, &node.chars[nodeCharPos + 1], 2);
                if (nextTrieChar == input[inputPos]) {
                    searchRecursive(trie, node, input, inputLen, inputPos + 2,
                                    wordBuf, wordLen + 2, cost + tc, maxEditDist,
                                    results, maxResults, costs, nodeCharPos + 2, edits + 1, true);
                }
            } else if (childrenPtrSize(node.flags) > 0 && node.childCount > 0) {
                uint32_t childOff = node.childrenOffset;
                for (int ci = 0; ci < node.childCount; ci++) {
                    if (childOff >= trie.fileSize()) break;
                    TrieNode child = trie.readNode(childOff);
                    if (child.charCount == 0) break;
                    uint16_t childFirst;
                    std::memcpy(&childFirst, &child.chars[0], 2);
                    if (childFirst == input[inputPos]) {
                        searchRecursive(trie, child, input, inputLen, inputPos + 2,
                                        wordBuf, wordLen + 2, cost + tc, maxEditDist,
                                        results, maxResults, costs, 1, edits + 1, true);
                    }
                    childOff += computeNodeSize(child);
                }
            }
        }

        return;
    }

    // All characters of this node have been consumed.
    // If terminal, compute score and possibly record candidate.
    if (node.flags & FLAG_TERMINAL) {
        // Remaining input chars would need to be inserted (extra chars)
        int remaining = inputLen - inputPos;
        float remainCost = cost + static_cast<float>(remaining) * 1.0f;
        // One swap and nothing else is one cheap edit, below a neighbouring key (#1110).
        // A swap among other edits keeps kSwapCost: the word is two edits away, and the
        // ranking and the 1.2 bar of #1078 were set with two-edit words at that price.
        if (swapped && edits + remaining == 1) remainCost = costs.loneTransposition;
        if (remainCost <= maxEditDist) {
            float maxFreqF = static_cast<float>(trie.maxFreq());
            float freqNorm = (maxFreqF > 0) ? static_cast<float>(node.frequency) / 65535.0f : 0.0f;
            float score = freqNorm * (1.0f - remainCost / maxEditDist);

            Candidate c;
            utf16ToUtf8(wordBuf, wordLen, c.word, sizeof(c.word));
            c.score = score;
            c.cost = remainCost;
            c.frequency = node.frequency;
            insertCandidate(results, c, maxResults);
        }
    }

    // Recurse into children
    int ptrSize = childrenPtrSize(node.flags);
    if (ptrSize > 0 && node.childCount > 0) {
        uint32_t childOff = node.childrenOffset;
        for (int ci = 0; ci < node.childCount; ci++) {
            if (childOff >= trie.fileSize()) break;
            TrieNode child = trie.readNode(childOff);
            if (child.charCount == 0) break;

            searchRecursive(trie, child, input, inputLen, inputPos,
                            wordBuf, wordLen, cost, maxEditDist,
                            results, maxResults, costs, 0, edits, swapped);

            childOff += computeNodeSize(child);
        }
    }
}

std::vector<Candidate> Scorer::correct(const Trie& trie,
                                        const uint16_t* input, int inputLen,
                                        float maxEditDist,
                                        int maxResults) const {
    std::vector<Candidate> results;
    if (inputLen <= 0 || !trie.rootData()) return results;

    uint16_t wordBuf[128];
    CostModel costs{proximityMap_, accentCostTable_, transpositionCost_};

    // Root children start at HEADER_SIZE with known count from header.
    uint32_t offset = HEADER_SIZE;
    int rootCount = static_cast<int>(trie.rootChildCount());
    for (int ri = 0; ri < rootCount && offset < trie.fileSize(); ri++) {
        TrieNode node = trie.readNode(offset);
        if (node.charCount == 0) break;

        searchRecursive(trie, node, input, inputLen, 0,
                        wordBuf, 0, 0.0f, maxEditDist,
                        results, maxResults, costs, 0, 0, false);

        offset += computeNodeSize(node);
    }

    return results;
}

// Note: the search() private method declared in the header is implemented via
// the correct() method above which uses the static searchRecursive function.
// The header declaration is kept for API compatibility but the recursive
// approach uses a static function instead.

void Scorer::search(const Trie& /*trie*/,
                    uint32_t /*nodeOffset*/, int /*childIndex*/, int /*childCount*/,
                    const uint16_t* /*input*/, int /*inputLen*/, int /*inputPos*/,
                    uint16_t* /*wordBuf*/, int /*wordLen*/,
                    float /*cost*/, float /*maxEditDist*/,
                    std::vector<Candidate>& /*results*/, int /*maxResults*/) const {
    // Implemented via searchRecursive static function called from correct().
}

} // namespace dictus
