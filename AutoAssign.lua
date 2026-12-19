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

-- Keep the draft and its net changes against the live baseline in sync.
local function stage(plan, id, key, value)
    local before = plan.before[id]
    local old = before.classes[key]
    if key == "AURA" then old = before.aura end
    local changes = plan.changes[id]
    local edit = changes and changes[key]
    if value == old then
        if edit then
            for i, pending in ipairs(plan.edits) do
                if pending == edit then
                    table.remove(plan.edits, i)
                    break
                end
            end
            changes[key] = nil
            if not next(changes) then plan.changes[id] = nil end
        end
    elseif edit then
        edit.value = value
    else
        edit = { id = id, key = key, value = value, old = old }
        plan.edits[#plan.edits + 1] = edit
        plan.changes[id] = changes or {}
        plan.changes[id][key] = edit
    end
    set(plan.assignments[id], key, value)
end

-- Capabilities are separate for each report type: an ASELF without a SELF
-- never gives us permission to guess a paladin's blessings (or vice versa).
function addon.PlanAssignments(view, capabilities)
    local roster = view.roster
    local plan = { roster = roster, assignments = {}, changes = {}, edits = {}, before = {},
        capabilities = capabilities, demo = view.demo }
    local groups, classes, online = {}, {}, {}
    for _, member in ipairs(roster.members) do
        classes[member.class] = classes[member.class] or {}
        table.insert(classes[member.class], member)
    end
    for _, p in ipairs(roster.paladins) do
        plan.before[p.id] = rowCopy(view.assignments[p.id])
        plan.assignments[p.id] = rowCopy(view.assignments[p.id])
        local group = p.subgroup
        if roster.kind ~= "raid" then group = 1 end
        if capabilities[p.id] ~= false then
            online[#online + 1] = p
            if group then
                groups[group] = groups[group] or {}
                table.insert(groups[group], p)
            end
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
            if value ~= c.current then stage(plan, c.id, key, value) end
        end
    end

    for _, class in ipairs(addon.classes) do
        if classes[class] then distribute(class, priorities[class], online, classes[class]) end
    end
    for i = 1, 8 do
        if groups[i] then distribute("AURA", auras, groups[i]) end
    end
    return plan
end

local function known(choices, spells, demo)
    if not demo and not spells then return end
    local result = {}
    for _, key in ipairs(choices) do
        local skill = spells and spells[key]
        if demo or (skill and skill.rank > 0) then result[key] = true end
    end
    return result
end

local function capabilities(view)
    local result, missing, editable = {}, 0, 0
    for _, p in ipairs(view.roster.paladins) do
        local online = view.demo or p.isPlayer or (p.unit and UnitIsConnected(p.unit))
        -- nil = fixed row; false = offline, so don't count its coverage.
        if not issecretvalue(online) and online == false then
            result[p.id] = false
        elseif not issecretvalue(online) and online and (view.demo or not addon.EditBlock(p)) then
            editable = editable + 1
            local blessings, auraSkills
            if p.isPlayer then
                blessings, auraSkills = view.spells, view.spells
            elseif not view.demo then
                blessings, auraSkills = addon.ReportedBlessings(p.id), addon.ReportedAuras(p.id)
                if not blessings or not auraSkills then missing = missing + 1 end
            end
            result[p.id] = {
                blessings = known(addon.AssignmentChoices("ALL", p.id), blessings, view.demo),
                auras = known(addon.AssignmentChoices("AURA", p.id), auraSkills, view.demo),
            }
        end
    end
    return result, missing, editable
end

function addon.AutoPreview()
    if InCombatLockdown() then return nil, "Auto Assign is unavailable in combat." end
    local view = addon.View()
    local caps, missing, editable = capabilities(view)
    if editable == 0 then return nil, "No editable online paladins." end
    local plan = addon.PlanAssignments(view, caps)
    plan.partner, plan.missing, plan.done = addon.Partner(), missing, 0
    if #plan.edits == 0 then
        return nil, missing > 0 and "No changes. Try Refresh to request missing spell reports."
            or "No changes for the available spells and assignments."
    end
    return plan
end

local function equal(a, b)
    if a == b then return true end
    if not a or not b then return false end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Compare the current state with what was previewed plus our own accepted
-- edits. Never overwrite an incoming change while a batch is in flight.
local function current(plan, view)
    if plan.roster ~= view.roster or plan.demo ~= view.demo or plan.partner ~= addon.Partner() then return false end
    local caps = capabilities(view)
    for id, before in pairs(plan.before) do
        local a, b = plan.capabilities[id], caps[id]
        if a ~= b and (not a or not b or not equal(a.blessings, b.blessings)
            or not equal(a.auras, b.auras)) then return false end
        local row = view.assignments[id] or {}
        if before.aura ~= row.aura or not equal(before.classes, row.classes or {})
            or not equal(before.overrides, row.overrides or {}) then return false end
    end
    return true
end

function addon.EditAutoDraft(plan, id, key, value)
    if plan.applying then return nil, "Auto Assign is already applying." end
    if InCombatLockdown() then return nil, "Auto Assign is unavailable in combat." end
    if not current(plan, addon.View()) then return nil, "Group or assignments changed. Preview again." end
    if not plan.capabilities[id] then return nil, "That paladin is read only in this draft." end
    if key ~= "AURA" and not addon.Slot(addon.classes, key) then return nil, "Unknown class." end
    if value and not addon.Slot(addon.AssignmentChoices(key, id), value) then
        return nil, "Spell unavailable for this assignment."
    end
    stage(plan, id, key, value)
    return true
end

-- Return true when finished, false to continue, or nil plus a stop reason.
function addon.ApplyAutoStep(plan)
    if InCombatLockdown() then return nil, "Entered combat." end
    local view = addon.View()
    if not current(plan, view) then return nil, "Group or assignments changed. Preview again." end
    if view.demo then
        view.assignments = plan.assignments
        plan.done = #plan.edits
        return true
    end
    local edit = plan.edits[plan.done + 1]
    if not edit then return true end
    if not plan.partner and not addon.LocalOnly() and addon.EditBusy() then
        plan.waiting = plan.waiting or GetTime()
        if GetTime() - plan.waiting > 5 then return nil, "Sync busy. Preview again." end
        return false
    end
    plan.waiting = nil
    local ok, reason = addon.Edit(edit.id, edit.key, edit.value)
    if not ok then return nil, reason end
    set(plan.before[edit.id], edit.key, edit.value)
    plan.done = plan.done + 1
    return plan.done == #plan.edits
end
