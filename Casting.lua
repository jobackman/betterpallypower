local _, addon = ...

-- Count carried Symbols of Kings only. An unreadable count isn't proof
-- of empty bags, so don't change the preferred spell in that case.
function addon.SymbolCount()
    local count = C_Item.GetItemCount(21177)
    if not issecretvalue(count) then return count end
end

-- Only keep a queue after a failure. Rebuild it with fresh observations,
-- dropping resolved/changed assignments and appending new reminders.
function addon.UpdateCastQueue(task, previous)
    local current, queue = {}, {}
    for _, list in ipairs({task.missing, task.expiring}) do
        for _, target in ipairs(list) do current[target.member.id] = target end
    end
    local failed = false
    for _, old in ipairs(previous) do
        local target = current[old.member.id]
        if target and target.spell == old.spell then
            target.failure = old.failure
            if target.failure then failed = true end
            queue[#queue + 1] = target
            current[old.member.id] = nil
        end
    end
    if not failed then return end
    for _, list in ipairs({task.missing, task.expiring}) do
        for _, target in ipairs(list) do
            if current[target.member.id] then queue[#queue + 1] = target end
        end
    end
    task.queue, task.spell = queue, queue[1].spell
end

function addon.RotateCastTarget(task, reason)
    local queue = task.queue or {}
    if not task.queue then
        for _, target in ipairs(task.missing) do queue[#queue + 1] = target end
        for _, target in ipairs(task.expiring) do queue[#queue + 1] = target end
    end
    local target = table.remove(queue, 1)
    target.failure = reason
    queue[#queue + 1] = target
    task.queue, task.spell = queue, queue[1].spell
end

-- Both clicks use the same target shown in the tooltip. Never let a
-- class-wide cast overwrite an exception, even if it's already covered.
function addon.TrackerActions(task, view, symbols)
    if view.demo then return end
    local spells = view.spells
    if not task.class then return view.roster.player, spells[task.spell] end

    local target = (task.queue and task.queue[1]) or task.missing[1] or task.expiring[1]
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
