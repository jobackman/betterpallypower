local _, addon = ...

-- Describe buttons only. The secure template, never this planner, casts.
function addon.CastPlan(view, availability)
    local roster, actions = view.roster, {}
    local player = roster.player
    local row = player and player.class == "PALADIN" and view.assignments[player.id]
    if not row then return actions end
    local spells = view.spells or {}

    local function add(spell, target, class)
        local known = spells[spell]
        actions[#actions + 1] = {
            spell = spell, class = class, target = target,
            id = not view.demo and known and known.id or nil,
        }
    end
    if row.aura then add(row.aura, player) end

    for _, class in ipairs(addon.classes) do
        local members, firstAvailable, mixed = {}, nil, false
        local default = row.classes[class]
        for _, member in ipairs(roster.members) do
            if member.class == class then
                members[#members + 1] = member
                if row.overrides[member.id] then mixed = true end
                if not firstAvailable and (view.demo or not availability(member)) then
                    firstAvailable = member
                end
            end
        end

        -- Don't spend a reagent on a single player, and never risk a
        -- class-wide cast overwriting an individual assignment.
        local greater = default and "GREATER_" .. default
        if not mixed and #members > 1 and greater and (view.demo or spells[greater]) then
            add(greater, firstAvailable, class)
        else
            for _, member in ipairs(members) do
                local spell = row.overrides[member.id] or default
                if spell then add(spell, member) end
            end
        end
    end
    return actions
end
