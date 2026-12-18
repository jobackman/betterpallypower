local _, addon = ...

-- Ordered by usefulness, not protocol slot. Avoid mana buffs on non-mana
-- classes and melee buffs on pure casters. Hybrids default to Kings.
local physical = { "MIGHT", "KINGS", "LIGHT" }
local caster = { "WISDOM", "KINGS", "LIGHT" }
local hybrid = { "KINGS", "WISDOM", "MIGHT", "LIGHT" }
local priorities = {
    WARRIOR = physical, ROGUE = physical,
    PRIEST = caster, MAGE = caster, WARLOCK = caster,
    HUNTER = { "MIGHT", "KINGS", "WISDOM", "LIGHT" },
    PALADIN = hybrid, DRUID = hybrid, SHAMAN = hybrid,
}
local auras = { "DEVOTION", "CONCENTRATION", "RETRIBUTION", "SHADOW", "FROST", "FIRE" }

-- Match spells to distinct casters. Prefer existing assignments, then free
-- casters. Only move a previous pick if we can still cover its spell.
local function match(priority, candidates)
    local picks = {}
    local function place(spell, seen)
        for pass = 1, 3 do
            for _, c in ipairs(candidates) do
                local previous = picks[c]
                local preference = previous and 3 or c.current == spell and 1 or 2
                if pass == preference and not seen[c] and c.can[spell] then
                    seen[c] = true
                    if not previous or place(previous, seen) then
                        picks[c] = spell
                        return true
                    end
                end
            end
        end
    end
    for _, spell in ipairs(priority) do place(spell, {}) end
    return picks
end

local function copy(t)
    local result = {}
    for k, v in pairs(t or {}) do result[k] = v end
    return result
end

local function rowCopy(row)
    row = row or {}
    return { classes = copy(row.classes), overrides = copy(row.overrides), aura = row.aura }
end

local function set(row, key, value)
    if key == "AURA" then row.aura = value else row.classes[key] = value end
end

-- Capabilities are separate for each report type: an ASELF without a SELF
-- never gives us permission to guess a paladin's blessings (or vice versa).
function addon.PlanAssignments(view, capabilities)
    local roster = view.roster
    local plan = { roster = roster, assignments = {}, changes = {}, edits = {}, before = {},
        capabilities = capabilities, demo = view.demo }
    local groups, classes = {}, {}
    for _, member in ipairs(roster.members) do
        classes[member.class] = classes[member.class] or {}
        table.insert(classes[member.class], member)
    end
    for _, p in ipairs(roster.paladins) do
        plan.before[p.id] = rowCopy(view.assignments[p.id])
        plan.assignments[p.id] = rowCopy(view.assignments[p.id])
        local group = p.subgroup
        if roster.kind ~= "raid" then group = 1 end
        if group then
            groups[group] = groups[group] or {}
            table.insert(groups[group], p)
        end
    end

    local function distribute(key, spells, paladins, targets)
        local candidates, fixed = {}, {}
        for _, p in ipairs(paladins) do
            local row, caps = plan.before[p.id], capabilities[p.id]
            local current = row.classes[key]
            if key == "AURA" then current = row.aura end
            local known = caps and caps[key == "AURA" and "auras" or "blessings"]
            local active = not targets
            for _, target in ipairs(targets or {}) do
                local override = row.overrides[target.id]
                if override then
                    fixed[override] = fixed[override] or {}
                    fixed[override][target.id] = true
                else
                    active = true
                end
            end
            if known and next(known) and active then
                candidates[#candidates + 1] = { id = p.id, current = current, can = copy(known) }
            elseif current and active then
                if not targets then
                    fixed[current] = true
                else
                    fixed[current] = fixed[current] or {}
                    for _, target in ipairs(targets) do
                        if not row.overrides[target.id] then fixed[current][target.id] = true end
                    end
                end
            end
        end
        -- A class default must not duplicate another caster's fixed blessing
        -- on any recipient who would actually receive that default.
        for _, c in ipairs(candidates) do
            for spell, covered in pairs(fixed) do
                if not targets then
                    c.can[spell] = nil
                else
                    for id in pairs(covered) do
                        if not plan.before[c.id].overrides[id] then c.can[spell] = nil end
                    end
                end
            end
        end
        local picks = match(spells, candidates)
        for _, c in ipairs(candidates) do
            local value = picks[c]
            if value ~= c.current then
                local edit = { id = c.id, key = key, value = value, old = c.current }
                plan.edits[#plan.edits + 1] = edit
                plan.changes[c.id] = plan.changes[c.id] or {}
                plan.changes[c.id][key] = edit
                set(plan.assignments[c.id], key, value)
            end
        end
    end

    for _, class in ipairs(addon.classes) do
        if classes[class] then distribute(class, priorities[class], roster.paladins, classes[class]) end
    end
    for i = 1, 8 do
        if groups[i] then distribute("AURA", auras, groups[i]) end
    end
    return plan
end
