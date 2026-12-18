local _, addon = ...

-- Assignment intent only, not observed buffs. An override replaces that
-- caster's class default for one player, rather than adding a second spell.
function addon.AssignmentWarnings(roster, assignments)
    local result = { missing = {}, blessings = {}, auras = {} }
    for _, target in ipairs(roster.members) do
        if addon.Slot(addon.classes, target.class) then
            local spells = {}
            for _, paladin in ipairs(roster.paladins) do
                local row = assignments[paladin.id]
                local spell = row and (row.overrides[target.id] or row.classes[target.class])
                if spell then
                    spells[spell] = spells[spell] or {}
                    table.insert(spells[spell], paladin.id)
                end
            end
            if not next(spells) then
                local list = result.missing[target.class] or {}
                result.missing[target.class] = list
                list[#list + 1] = target.name
            end
            for spell, casters in pairs(spells) do
                if #casters > 1 then
                    for _, id in ipairs(casters) do
                        local classes = result.blessings[id] or {}
                        result.blessings[id] = classes
                        local duplicates = classes[target.class] or {}
                        classes[target.class] = duplicates
                        local targets = duplicates[spell] or {}
                        duplicates[spell] = targets
                        targets[#targets + 1] = target.name
                    end
                end
            end
        end
    end

    local groups = {}
    for _, paladin in ipairs(roster.paladins) do
        local group = roster.kind == "raid" and paladin.subgroup or nil
        if roster.kind ~= "raid" then group = 1 end
        local row = assignments[paladin.id]
        local aura = row and row.aura
        -- Unknown subgroup data is not evidence that two auras overlap.
        if group and aura then
            groups[group] = groups[group] or {}
            local casters = groups[group][aura] or {}
            groups[group][aura] = casters
            casters[#casters + 1] = paladin
        end
    end
    for _, auras in pairs(groups) do
        for _, casters in pairs(auras) do
            if #casters > 1 then
                for _, paladin in ipairs(casters) do
                    local others = {}
                    for _, other in ipairs(casters) do
                        if other ~= paladin then others[#others + 1] = other.name end
                    end
                    result.auras[paladin.id] = others
                end
            end
        end
    end
    return result
end
