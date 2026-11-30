-- Golden champions: a rare enemy spawns with many times its normal health.
--
-- Older Entangled Worlds builds (before 1.6.4) had a health sync bug where an
-- enemy's max hp could only ever go up, so now and then an enemy ended up with
-- thousands of hp. Vanilla drop_money.lua pays 10 gold per point of max hp, so
-- killing one dropped piles of big gold nuggets. The bug was fixed upstream (and
-- is fixed here), which took the fun with it. This brings the fun back on
-- purpose, without the desync.
--
-- Each peer rolls only for enemies it spawned itself (they become its own synced
-- entities right after this hook). The new max hp reaches every other peer
-- through normal entity sync, and each peer's copy runs drop_money.lua against
-- that max hp, so everyone gets the big payout.

local module = {}

-- Max hp is in Noita's internal units: 1 unit shows as 25 hp in game.
local HP_MULT_MIN = 20
local HP_MULT_MAX = 50
local MIN_MAX_HP = 80 -- at least 2,000 hp shown, so even a rat is worth chasing
local MAX_MAX_HP = 400 -- at most 10,000 hp shown, so it stays killable

local ROLLED_VAR = "ew_champion_rolled"

local excluded_tags = {
    "ew_des", -- a copy of another peer's entity: its owner already rolled
    "ew_peer",
    "ew_notplayer",
    "polymorphed_player",
    "player_unit",
    "boss",
    "miniboss",
    "boss_dragon",
    "ew_unique",
}

local function chance()
    local n = tonumber(ctx.proxy_opt.golden_champion_chance)
    if n == nil then
        return 250
    end
    return n
end

local function drops_gold(ent)
    for _, lua in ipairs(EntityGetComponentIncludingDisabled(ent, "LuaComponent") or {}) do
        if ComponentGetValue2(lua, "script_death") == "data/scripts/items/drop_money.lua" then
            return true
        end
    end
    return false
end

local function is_candidate(ent)
    if not EntityGetIsAlive(ent) or EntityGetRootEntity(ent) ~= ent then
        return false
    end
    if not EntityHasTag(ent, "enemy") then
        return false
    end
    for _, tag in ipairs(excluded_tags) do
        if EntityHasTag(ent, tag) then
            return false
        end
    end
    if EntityGetFirstComponentIncludingDisabled(ent, "BossHealthBarComponent") ~= nil then
        return false
    end
    if EntityGetFirstComponentIncludingDisabled(ent, "WormComponent") ~= nil then
        return false
    end
    -- No gold, no point: skips eggs, summons and other no_gold_drop enemies.
    if not drops_gold(ent) then
        return false
    end
    for _, var in ipairs(EntityGetComponentIncludingDisabled(ent, "VariableStorageComponent") or {}) do
        local name = ComponentGetValue2(var, "name")
        if name == ROLLED_VAR or name == "ew_gid_lid" or ComponentHasTag(var, "no_gold_drop") then
            return false
        end
    end
    return true
end

local function make_champion(ent, damage_model)
    local max_hp = ComponentGetValue2(damage_model, "max_hp")
    if max_hp == nil or max_hp <= 0 then
        return
    end
    local mult = Random(HP_MULT_MIN, HP_MULT_MAX)
    local new_max = math.min(math.max(max_hp * mult, MIN_MAX_HP), MAX_MAX_HP)
    if new_max <= max_hp then
        return
    end
    ComponentSetValue2(damage_model, "max_hp", new_max)
    ComponentSetValue2(damage_model, "hp", new_max)
    local cap = ComponentGetValue2(damage_model, "max_hp_cap")
    if cap > 0 and cap < new_max then
        ComponentSetValue2(damage_model, "max_hp_cap", new_max)
    end

    EntityAddTag(ent, "ew_golden_champion")
    -- Gold sparkle so players can tell it apart. Added before entity sync
    -- serializes the enemy, so other peers see it too.
    EntityLoadToEntity("mods/goyim.ew/files/system/golden_champion/sparkle.xml", ent)
end

function module.on_new_entity(arr)
    local n = chance()
    if n <= 0 then
        return
    end
    for _, ent in ipairs(arr) do
        if is_candidate(ent) then
            local damage_model = EntityGetFirstComponentIncludingDisabled(ent, "DamageModelComponent")
            if damage_model ~= nil then
                EntityAddComponent2(ent, "VariableStorageComponent", { name = ROLLED_VAR })
                local x, y = EntityGetTransform(ent)
                SetRandomSeed(x + ent, y + GameGetFrameNum())
                if Random(1, n) == 1 then
                    make_champion(ent, damage_model)
                end
            end
        end
    end
end

return module
