local _, addon = ...

-- Both clicks use the same target shown in the tooltip. Never let a
-- class-wide cast overwrite an exception, even if it's already covered.
function addon.TrackerActions(task, view)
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
    return target.member, greater or normal, normal
end
