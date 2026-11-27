local _, addon = ...
-- WoW Forever forbids addons to read the combat log, so the killer cannot be read
-- directly. Instead, evidence is collected while you fight: a hostile player who has
-- you targeted scores a little, and more when you lose health at the same time.
-- Scores halve every HALF_LIFE seconds. At death the best recent candidate is the
-- probable killer; "sure" only when nobody else comes close.
-- Targeting alone (0.1 per second) settles below MIN_SCORE, so a player who only watched
-- you die to a mob is never recorded as your killer.
local Guess = {WINDOW = 15, HALF_LIFE = 6, WEIGHT_TARGETING = 0.1, WEIGHT_DAMAGE = 3, WEIGHT_ATTACKED = 0.5, MIN_SCORE = 1.5}
addon.KillerGuess = Guess

function Guess.New() return {evidence = {}} end

local function Decayed(entry, now)
    local age = math.max(0, now - entry.last)
    return entry.score * 0.5 ^ (age / Guess.HALF_LIFE)
end

-- key: player key; snapshot: what the unit showed at that moment (optional).
function Guess.Observe(state, key, now, weight, snapshot)
    if not key then return end
    local entry = state.evidence[key]
    if not entry then
        entry = {score = 0, last = now, first = now}
        state.evidence[key] = entry
    end
    entry.score = Decayed(entry, now) + (weight or Guess.WEIGHT_TARGETING)
    entry.last = now
    if snapshot then entry.snapshot = snapshot end
end

-- Drops old evidence so the table stays small during long sessions.
function Guess.Prune(state, now)
    for key, entry in pairs(state.evidence) do
        if now - entry.last > Guess.WINDOW then state.evidence[key] = nil end
    end
end

-- Returns {key, score, snapshot, sure, others = {key, ...}} or nil when no hostile player
-- was involved recently (then the death was most likely not PvP).
function Guess.Result(state, now)
    local candidates = {}
    for key, entry in pairs(state.evidence) do
        if now - entry.last <= Guess.WINDOW then
            candidates[#candidates + 1] = {key = key, score = Decayed(entry, now), snapshot = entry.snapshot}
        end
    end
    if #candidates == 0 then return nil end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.key < b.key
    end)
    local best = candidates[1]
    -- Only being looked at is not enough: someone must have been there while you lost health.
    if best.score < Guess.MIN_SCORE then return nil end
    local second = candidates[2]
    best.sure = not second or best.score >= second.score * 2
    best.others = {}
    for index = 2, #candidates do best.others[#best.others + 1] = candidates[index].key end
    return best
end

function Guess.Reset(state) state.evidence = {} end
