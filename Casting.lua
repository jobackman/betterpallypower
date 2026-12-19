local _, addon = ...

-- Count carried Symbols of Kings only. An unreadable count isn't proof
-- of empty bags, so don't change the preferred spell in that case.
function addon.SymbolCount()
    local count = C_Item.GetItemCount(21177)
    if not issecretvalue(count) then return count end
end

-- Both clicks use the same target shown in the tooltip. Never let a
-- class-wide cast overwrite an exception, even if it's already covered.
function addon.TrackerActions(task, view, symbols)
    if view.demo then return end
    local spells = view.spells
    if not task.class then return view.roster.player, spells[task.spell] end

    local target = task.missing[1] or task.expiring[1]
    local normal = spells[target.spell]
    local greater = spells["GREATER_" .. target.spell]
    for _, other in ipairs(task.targets) do
        if other.override or other.spell ~= target.spell then
            greater = nil
            break
        end
    end
    local depleted = greater ~= nil and symbols == 0
    if depleted then greater = nil end
    if addon.settings.preferNormal and normal then return target.member, normal, greater or normal, depleted end
    return target.member, greater or normal, normal, depleted
end
